type vec3 = float array

type particle = {
  mutable position : vec3;
  mutable velocity : vec3;
}

type system = {
  n : int;
  particles : particle array;
}

type parameters = {
  coulomb_k : float;
  friction : float;
  dt : float;
}

type evolution = {
  initial_energy : float;
  final_energy : float;
  best_energy : float;
  best : system;
}

let default_parameters =
  { coulomb_k = 0.1; friction = 0.1; dt = 0.1 }

let pi = 3.14159265358979323846
let two_pi = 2. *. pi
let epsilon = 1e-9

let is_finite value =
  match classify_float value with
  | FP_normal | FP_subnormal | FP_zero -> true
  | FP_infinite | FP_nan -> false

let validate_parameters params =
  if not (is_finite params.coulomb_k) || params.coulomb_k < 0. then
    invalid_arg "Simulation: coulomb_k must be finite and nonnegative";
  if not (is_finite params.friction) || params.friction < 0. then
    invalid_arg "Simulation: friction must be finite and nonnegative";
  if not (is_finite params.dt) || params.dt <= 0. then
    invalid_arg "Simulation: dt must be finite and positive"

let create n =
  if n < 1 then invalid_arg "Simulation.create: n must be at least 1";
  let particles =
    Array.init n (fun _ ->
      { position = [| 0.; 0.; 0. |];
        velocity = [| 0.; 0.; 0. |] })
  in
  { n = n; particles = particles }

let add a b =
  [| a.(0) +. b.(0); a.(1) +. b.(1); a.(2) +. b.(2) |]

let sub a b =
  [| a.(0) -. b.(0); a.(1) -. b.(1); a.(2) -. b.(2) |]

let scale v factor =
  [| v.(0) *. factor; v.(1) *. factor; v.(2) *. factor |]

let dot a b =
  a.(0) *. b.(0) +. a.(1) *. b.(1) +. a.(2) *. b.(2)

let norm v = sqrt (dot v v)

let distance a b = norm (sub a b)

let normalize v =
  let n = norm v in
  if n > epsilon then scale v (1. /. n) else Array.copy v

let set_position system i position =
  system.particles.(i).position <- Array.copy position

let copy_system system =
  let particles =
    Array.init system.n (fun i ->
      let particle = system.particles.(i) in
      { position = Array.copy particle.position;
        velocity = Array.copy particle.velocity })
  in
  { n = system.n; particles = particles }

let validate_system system =
  Array.iteri
    (fun i particle ->
      if norm particle.position <= epsilon then
        invalid_arg
          (Printf.sprintf "Simulation: particle %d has no valid position" i))
    system.particles;
  for i = 0 to system.n - 2 do
    for j = i + 1 to system.n - 1 do
      if distance system.particles.(i).position system.particles.(j).position
         < epsilon
      then
        invalid_arg
          (Printf.sprintf
             "Simulation: particles %d and %d are coincident" i j)
    done
  done

let energy system =
  let total = ref 0. in
  for i = 0 to system.n - 2 do
    for j = i + 1 to system.n - 1 do
      let a = system.particles.(i).position in
      let b = system.particles.(j).position in
      let r = distance a b in
      total := !total +. (if r < epsilon then infinity else 1. /. r)
    done
  done;
  !total

let min_distance system =
  let result = ref infinity in
  for i = 0 to system.n - 2 do
    for j = i + 1 to system.n - 1 do
      let r =
        distance system.particles.(i).position system.particles.(j).position
      in
      if r < !result then result := r
    done
  done;
  !result

let forces params system =
  validate_parameters params;
  validate_system system;
  let result = Array.init system.n (fun _ -> [| 0.; 0.; 0. |]) in
  for i = 0 to system.n - 2 do
    for j = i + 1 to system.n - 1 do
      let a = system.particles.(i).position in
      let b = system.particles.(j).position in
      let delta = sub a b in
      let r2 = dot delta delta in
      let r = sqrt r2 in
      let force = scale delta (params.coulomb_k /. (r2 *. r)) in
      result.(i) <- add result.(i) force;
      result.(j) <- sub result.(j) force
    done
  done;
  result

let project_tangent vector position =
  let position_norm = norm position in
  if position_norm <= epsilon then
    invalid_arg "Simulation: cannot project onto an invalid position";
  let normal = scale position (1. /. position_norm) in
  sub vector (scale normal (dot vector normal))

let step ?(project_velocity = true) params system =
  let current_forces = forces params system in
  for i = 0 to system.n - 1 do
    let particle = system.particles.(i) in
    let old_position = Array.copy particle.position in
    let old_velocity = Array.copy particle.velocity in
    let friction = scale old_velocity (-1. *. params.friction) in
    let total_force = add current_forces.(i) friction in
    let tangential_force = project_tangent total_force old_position in
    let updated_velocity =
      add old_velocity (scale tangential_force params.dt)
    in
    let new_position =
      add old_position (scale old_velocity params.dt)
    in
    let normalized_position =
      if norm new_position > epsilon then normalize new_position
      else old_position
    in
    let new_velocity =
      if project_velocity then
        project_tangent updated_velocity normalized_position
      else
        updated_velocity
    in
    particle.velocity <- new_velocity;
    particle.position <- normalized_position
  done

let random_float rng =
  match rng with
  | Some state -> Random.State.float state 1.
  | None -> Random.float 1.

let random_uniform ?rng system =
  for i = 0 to system.n - 1 do
    let z = 2. *. random_float rng -. 1. in
    let phi = two_pi *. random_float rng in
    let radius = sqrt (max 0. (1. -. z *. z)) in
    set_position system i
      [| radius *. cos phi; radius *. sin phi; z |];
    system.particles.(i).velocity <- [| 0.; 0.; 0. |]
  done

let random_cube ?rng system =
  let rec sample () =
    let x = 2. *. random_float rng -. 1. in
    let y = 2. *. random_float rng -. 1. in
    let z = 2. *. random_float rng -. 1. in
    if x *. x +. y *. y +. z *. z < epsilon *. epsilon then sample ()
    else [| x; y; z |]
  in
  for i = 0 to system.n - 1 do
    set_position system i (normalize (sample ()));
    system.particles.(i).velocity <- [| 0.; 0.; 0. |]
  done

let random_angles ?rng system =
  for i = 0 to system.n - 1 do
    let theta = pi *. random_float rng in
    let phi = two_pi *. random_float rng in
    set_position system i
      [| sin theta *. cos phi; sin theta *. sin phi; cos theta |];
    system.particles.(i).velocity <- [| 0.; 0.; 0. |]
  done

let modulo_two_pi x =
  let result = mod_float x two_pi in
  if result < 0. then result +. two_pi else result

let spiral system =
  let hw = 3.6 in
  let kspirale = hw /. sqrt (float_of_int system.n) in
  let phi = ref 0. in
  for i = 0 to system.n - 1 do
    let h =
      if system.n > 1 then
        (2. *. float_of_int i /. float_of_int (system.n - 1)) -. 1.
      else
        1.
    in
    let h = max (-1.) (min 1. h) in
    let theta = acos h in
    if i = 0 || i = system.n - 1 then
      phi := 0.
    else begin
      let denominator = sqrt (max 1e-12 (1. -. h *. h)) in
      phi := modulo_two_pi (!phi +. kspirale /. denominator)
    end;
    set_position system i
      [| sin theta *. cos !phi; sin theta *. sin !phi; cos theta |];
    system.particles.(i).velocity <- [| 0.; 0.; 0. |]
  done

let evolve ?(project_velocity = true) params system steps =
  if steps < 0 then invalid_arg "Simulation.evolve: steps must be nonnegative";
  validate_parameters params;
  validate_system system;
  let initial_energy = energy system in
  let best = ref (copy_system system) in
  let best_energy = ref initial_energy in
  for _ = 1 to steps do
    step ~project_velocity params system;
    let current_energy = energy system in
    if current_energy < !best_energy then begin
      best := copy_system system;
      best_energy := current_energy
    end
  done;
  { initial_energy = initial_energy;
    final_energy = energy system;
    best_energy = !best_energy;
    best = !best }

open Simulation

let validate_options step_size tolerance =
  if not (is_finite step_size) || step_size <= 0. then
    invalid_arg "Optimizer: step_size must be finite and positive";
  if not (is_finite tolerance) || tolerance <= 0. then
    invalid_arg "Optimizer: tolerance must be finite and positive"

let gradient system =
  validate_system system;
  let result = Array.init system.n (fun _ -> [| 0.; 0.; 0. |]) in
  for i = 0 to system.n - 2 do
    for j = i + 1 to system.n - 1 do
      let a = system.particles.(i).position in
      let b = system.particles.(j).position in
      let delta = sub a b in
      let r2 = dot delta delta in
      let r = sqrt r2 in
      let derivative = scale delta (1. /. (r2 *. r)) in
      result.(i) <- sub result.(i) derivative;
      result.(j) <- add result.(j) derivative
    done
  done;
  result

let copy_positions source destination =
  Array.iteri
    (fun i particle ->
      destination.particles.(i).position <- Array.copy particle.position;
      destination.particles.(i).velocity <- Array.copy particle.velocity)
    source.particles

let minimize ?(step_size = 0.1) ?(tolerance = 1e-8) system steps =
  if steps < 0 then invalid_arg "Optimizer.minimize: steps must be nonnegative";
  validate_options step_size tolerance;
  validate_system system;
  let initial_energy = energy system in
  let current_energy = ref initial_energy in
  let best_energy = ref initial_energy in
  let best = ref (copy_system system) in
  let alpha = ref step_size in
  let iteration = ref 0 in
  let searching = ref true in
  while !searching && !iteration < steps do
    let current_gradient = gradient system in
    let tangent_gradient =
      Array.init system.n (fun i ->
        project_tangent current_gradient.(i) system.particles.(i).position)
    in
    let gradient_squared =
      Array.fold_left
        (fun total vector -> max total (dot vector vector))
        0. tangent_gradient
    in
    if sqrt gradient_squared <= tolerance then
      searching := false
    else begin
      let accepted = ref false in
      let attempts = ref 0 in
      while not !accepted && !attempts < 40 do
        let candidate = copy_system system in
        Array.iteri
          (fun i particle ->
            let direction = scale tangent_gradient.(i) (-1.) in
            let position =
              normalize (add particle.position (scale direction !alpha))
            in
            set_position candidate i position)
          system.particles;
        let candidate_energy = energy candidate in
        if is_finite candidate_energy && candidate_energy < !current_energy then begin
          copy_positions candidate system;
          current_energy := candidate_energy;
          best_energy := candidate_energy;
          best := copy_system system;
          alpha := min 1. (!alpha *. 1.5);
          accepted := true
        end else begin
          alpha := !alpha *. 0.5;
          incr attempts
        end
      done;
      if not !accepted then searching := false
    end;
    incr iteration
  done;
  { initial_energy = initial_energy;
    final_energy = energy system;
    best_energy = !best_energy;
    best = !best }

let multistart ?(step_size = 0.1) ?(tolerance = 1e-8)
    ~rng ~restarts n steps initialize =
  if restarts < 1 then invalid_arg "Optimizer.multistart: restarts must be positive";
  let best_result = ref None in
  for _ = 1 to restarts do
    let seed = Random.State.int rng 1_000_000_000 in
    let local_rng = Random.State.make [| seed |] in
    let system = create n in
    initialize local_rng system;
    let result = minimize ~step_size ~tolerance system steps in
    match !best_result with
    | None -> best_result := Some result
    | Some current ->
        if result.best_energy < current.best_energy then
          best_result := Some result
  done;
  match !best_result with
  | Some result -> result
  | None -> assert false

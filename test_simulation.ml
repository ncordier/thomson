open Simulation

let check condition message =
  if not condition then failwith message

let close actual expected tolerance =
  abs_float (actual -. expected) <= tolerance

let system_of_positions positions =
  let system = create (Array.length positions) in
  Array.iteri (fun i position -> set_position system i position) positions;
  system

let test_antipodal () =
  let system =
    system_of_positions
      [| [| 1.; 0.; 0. |]; [| (-1.); 0.; 0. |] |]
  in
  check (close (energy system) 0.5 1e-12) "antipodal energy";
  check (close (min_distance system) 2. 1e-12) "antipodal distance"

let test_tetrahedron () =
  let a = 1. /. sqrt 3. in
  let system =
    system_of_positions
      [| [| a; a; a |];
         [| a; (-1. *. a); (-1. *. a) |];
         [| (-1. *. a); a; (-1. *. a) |];
         [| (-1. *. a); (-1. *. a); a |] |]
  in
  let expected_distance = sqrt (8. /. 3.) in
  check
    (close (min_distance system) expected_distance 1e-12)
    "tetrahedron distance";
  check
    (close (energy system) (6. /. expected_distance) 1e-12)
    "tetrahedron energy"

let test_explicit_euler () =
  let system =
    system_of_positions
      [| [| 1.; 0.; 0. |]; [| 0.; 1.; 0. |] |]
  in
  system.particles.(0).velocity <- [| 0.; 0.2; 0. |];
  let params =
    { coulomb_k = 2. *. sqrt 2.; friction = 0.; dt = 0.1 }
  in
  step params system;
  let p = system.particles.(0).position in
  let v = system.particles.(0).velocity in
  let new_length = sqrt (1. +. 0.02 *. 0.02) in
  check (close p.(0) (1. /. new_length) 1e-12) "explicit Euler x";
  check (close p.(1) (0.02 /. new_length) 1e-12) "explicit Euler y";
  check (close p.(2) 0. 1e-12) "explicit Euler z";
  check (close v.(1) 0.1 1e-12) "velocity update"

let test_best_is_a_deep_copy () =
  let system =
    system_of_positions
      [| [| 1.; 0.; 0. |]; [| (-1.); 0.; 0. |] |]
  in
  system.particles.(0).velocity <- [| 0.3; 0.; 0. |];
  let result = evolve default_parameters system 0 in
  system.particles.(0).position <- [| 0.; 1.; 0. |];
  system.particles.(0).velocity <- [| 0.; 0.; 0. |];
  let saved_particle = result.best.particles.(0) in
  let saved_position = saved_particle.position in
  let saved_velocity = saved_particle.velocity in
  check (close saved_position.(0) 1. 1e-12) "best position copy";
  check (close saved_velocity.(0) 0.3 1e-12) "best velocity copy"

let test_single_particle () =
  let system = create 1 in
  spiral system;
  check (close (norm system.particles.(0).position) 1. 1e-12)
    "single-particle spiral";
  check (energy system = 0.) "single-particle energy";
  check (min_distance system = infinity) "single-particle minimum distance"

let test_collapsing_step () =
  let system = system_of_positions [| [| 1.; 0.; 0. |] |] in
  system.particles.(0).velocity <- [| (-10.); 0.; 0. |];
  let params = { coulomb_k = 0.; friction = 0.; dt = 0.1 } in
  step params system;
  check (close (norm system.particles.(0).position) 1. 1e-12)
    "collapsing step remains on sphere"

let test_invalid_particle_count () =
  let raised =
    try
      ignore (create 0);
      false
    with
    | Invalid_argument _ -> true
  in
  check raised "invalid particle count"

let () =
  test_antipodal ();
  test_tetrahedron ();
  test_explicit_euler ();
  test_best_is_a_deep_copy ();
  test_single_particle ();
  test_collapsing_step ();
  test_invalid_particle_count ();
  print_endline "All simulation tests passed."

open Simulation

let check condition message =
  if not condition then failwith message

let close actual expected tolerance =
  abs_float (actual -. expected) <= tolerance

let system_of_positions positions =
  let system = create (Array.length positions) in
  Array.iteri (fun i position -> set_position system i position) positions;
  system

let expect_invalid_argument message f =
  try
    f ();
    failwith message
  with
  | Invalid_argument _ -> ()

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

let euler_system () =
  let system =
    system_of_positions
      [| [| 1.; 0.; 0. |]; [| 0.; 1.; 0. |] |]
  in
  system.particles.(0).velocity <- [| 0.; 0.2; 0. |];
  system

let euler_parameters =
  { coulomb_k = 2. *. sqrt 2.; friction = 0.; dt = 0.1 }

let test_explicit_euler () =
  let system = euler_system () in
  step euler_parameters system;
  let p = system.particles.(0).position in
  let v = system.particles.(0).velocity in
  let new_length = sqrt (1. +. 0.02 *. 0.02) in
  check (close p.(0) (1. /. new_length) 1e-12) "explicit Euler x";
  check (close p.(1) (0.02 /. new_length) 1e-12) "explicit Euler y";
  check (close p.(2) 0. 1e-12) "explicit Euler z";
  check (close (dot p v) 0. 1e-12) "projected velocity is tangent"

let test_historical_integrator () =
  let historical = euler_system () in
  step ~project_velocity:false euler_parameters historical;
  check
    (close historical.particles.(0).velocity.(1) 0.1 1e-12)
    "historical velocity update";
  let make_single () =
    let system = system_of_positions [| [| 1.; 0.; 0. |] |] in
    system.particles.(0).velocity <- [| 1.; 0.; 0. |];
    system
  in
  let params = { coulomb_k = 0.; friction = 0.; dt = 0.1 } in
  let radial = make_single () in
  step ~project_velocity:false params radial;
  check
    (close radial.particles.(0).velocity.(0) 1. 1e-12)
    "historical radial velocity";
  let projected = make_single () in
  step params projected;
  check
    (close (norm projected.particles.(0).velocity) 0. 1e-12)
    "radial velocity removal"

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
  check
    (close saved_particle.position.(0) 1. 1e-12) "best position copy";
  check
    (close saved_particle.velocity.(0) 0.3 1e-12) "best velocity copy"

let test_single_particle () =
  let system = create 1 in
  spiral system;
  check (close (norm system.particles.(0).position) 1. 1e-12)
    "single-particle spiral";
  check (energy system = 0.) "single-particle energy";
  check (min_distance system = infinity) "single-particle minimum distance";
  let result = Optimizer.minimize system 5 in
  check (result.best_energy = 0.) "single-particle optimization"

let test_collapsing_step () =
  let system = system_of_positions [| [| 1.; 0.; 0. |] |] in
  system.particles.(0).velocity <- [| (-10.); 0.; 0. |];
  let params = { coulomb_k = 0.; friction = 0.; dt = 0.1 } in
  step params system;
  check (close (norm system.particles.(0).position) 1. 1e-12)
    "collapsing step remains on sphere";
  check (close (dot system.particles.(0).position system.particles.(0).velocity) 0. 1e-12)
    "collapsing step velocity is tangent"

let test_invalid_particle_count () =
  expect_invalid_argument "invalid particle count" (fun () -> create 0 |> ignore)

let test_invalid_steps () =
  let system = system_of_positions [| [| 1.; 0.; 0. |] |] in
  expect_invalid_argument "invalid Euler steps" (fun () ->
    evolve default_parameters system (-1) |> ignore);
  expect_invalid_argument "invalid optimizer steps" (fun () ->
    Optimizer.minimize system (-1) |> ignore)

let test_coincident_particles () =
  let system =
    system_of_positions [| [| 1.; 0.; 0. |]; [| 1.; 0.; 0. |] |]
  in
  check (energy system = infinity) "coincident energy";
  expect_invalid_argument "coincident Euler step" (fun () ->
    step default_parameters system |> ignore);
  expect_invalid_argument "coincident optimization" (fun () ->
    Optimizer.minimize system 1 |> ignore)

let test_zero_net_force () =
  let system = create 8 in
  random_uniform ~rng:(Random.State.make [| 42 |]) system;
  let total =
    Array.fold_left
      (fun sum force -> add sum force)
      [| 0.; 0.; 0. |] (forces default_parameters system)
  in
  check (norm total < 1e-12) "action-reaction force balance"

let test_step_invariants () =
  let system = create 6 in
  random_uniform ~rng:(Random.State.make [| 7 |]) system;
  let result = evolve default_parameters system 5 in
  Array.iter
    (fun particle ->
      check (close (norm particle.position) 1. 1e-12) "unit position";
      check (close (dot particle.position particle.velocity) 0. 1e-10)
        "tangent velocity")
    system.particles;
  check (result.best_energy <= result.initial_energy +. 1e-12)
    "best no worse than initial";
  check (result.best_energy <= result.final_energy +. 1e-12)
    "best no worse than final"

let test_seeded_initializers () =
  let first = create 8 in
  let second = create 8 in
  let different = create 8 in
  random_uniform ~rng:(Random.State.make [| 123 |]) first;
  random_uniform ~rng:(Random.State.make [| 123 |]) second;
  random_uniform ~rng:(Random.State.make [| 124 |]) different;
  Array.iteri
    (fun i particle ->
      Array.iteri
        (fun axis value ->
          check (close value second.particles.(i).position.(axis) 1e-15)
            "same seed reproduction")
        particle.position)
    first.particles;
  let differs =
    Array.exists
      (fun i ->
        Array.exists
          (fun axis ->
            not (close first.particles.(i).position.(axis)
                   different.particles.(i).position.(axis) 1e-15))
          [| 0; 1; 2 |])
      (Array.init 8 (fun i -> i))
  in
  check differs "different seeds differ";
  let initializers =
    [ (fun system -> random_uniform ~rng:(Random.State.make [| 1 |]) system);
      (fun system -> random_cube ~rng:(Random.State.make [| 1 |]) system);
      (fun system -> random_angles ~rng:(Random.State.make [| 1 |]) system);
      spiral ]
  in
  List.iter
    (fun initialize ->
      let system = create 7 in
      initialize system;
      Array.iter
        (fun particle ->
          check (close (norm particle.position) 1. 1e-12)
            "initializer unit position")
        system.particles)
    initializers

let test_optimizer_tetrahedron () =
  let system = create 4 in
  random_uniform ~rng:(Random.State.make [| 42 |]) system;
  let initial_energy = energy system in
  let result = Optimizer.minimize ~tolerance:1e-10 system 200 in
  let expected_energy = 6. /. sqrt (8. /. 3.) in
  check (result.final_energy <= initial_energy) "optimizer decreases energy";
  check (close result.best_energy expected_energy 1e-7)
    "optimizer tetrahedron energy";
  check
    (close (min_distance result.best) (sqrt (8. /. 3.)) 1e-5)
    "optimizer tetrahedron distance";
  Array.iter
    (fun particle ->
      check (close (norm particle.position) 1. 1e-12)
        "optimizer unit position")
    result.best.particles

let multistart_result seed =
  let rng = Random.State.make [| seed |] in
  Optimizer.multistart ~rng ~restarts:3 4 60
    (fun local_rng system -> random_uniform ~rng:local_rng system)

let test_multistart () =
  let first = multistart_result 99 in
  let second = multistart_result 99 in
  check (close first.best_energy second.best_energy 1e-14)
    "multistart reproduction";
  check (first.best_energy <= first.initial_energy +. 1e-12)
    "multistart best energy";
  expect_invalid_argument "invalid restart count" (fun () ->
    Optimizer.multistart ~rng:(Random.State.make [| 1 |]) ~restarts:0 4 10
      (fun _ system -> spiral system) |> ignore)

let tests =
  [ "antipodal", test_antipodal;
    "tetrahedron", test_tetrahedron;
    "explicit Euler", test_explicit_euler;
    "historical integrator", test_historical_integrator;
    "best deep copy", test_best_is_a_deep_copy;
    "single particle", test_single_particle;
    "collapsing step", test_collapsing_step;
    "invalid particle count", test_invalid_particle_count;
    "invalid steps", test_invalid_steps;
    "coincident particles", test_coincident_particles;
    "zero net force", test_zero_net_force;
    "step invariants", test_step_invariants;
    "seeded initializers", test_seeded_initializers;
    "optimizer tetrahedron", test_optimizer_tetrahedron;
    "multistart", test_multistart ]

let () =
  List.iter
    (fun (name, test) ->
      test ();
      Printf.printf "ok - %s\n" name)
    tests;
  Printf.printf "All %d simulation tests passed.\n" (List.length tests)

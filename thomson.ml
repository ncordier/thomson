open Simulation

let clamp_int low high value = max low (min high value)

let draw_projection system ax ay depth cx cy radius =
  Graphics.set_color Graphics.black;
  Graphics.draw_circle
    (int_of_float cx) (int_of_float cy) (int_of_float radius);
  for i = 0 to system.n - 1 do
    let p = system.particles.(i).position in
    let x = int_of_float (cx +. p.(ax) *. radius) in
    let y = int_of_float (cy -. p.(ay) *. radius) in
    let color = int_of_float (p.(depth) *. 127.5 +. 127.5) in
    let color = clamp_int 0 255 color in
    Graphics.set_color (Graphics.rgb 255 color 100);
    Graphics.fill_circle x y 2
  done

let draw_system system =
  Graphics.clear_graph ();
  let radius = 150. in
  draw_projection system 0 1 2 200. 200. radius;
  draw_projection system 1 2 0 550. 200. radius;
  draw_projection system 0 2 1 900. 200. radius

let show system =
  Graphics.open_graph "";
  draw_system system

let print_vector vector =
  Printf.printf "[| ";
  Array.iteri
    (fun i value ->
      if i > 0 then Printf.printf "; ";
      Printf.printf "%.17g" value)
    vector;
  Printf.printf " |]"

let print_particle particle =
  Printf.printf "[| ";
  print_vector particle.position;
  Printf.printf "; ";
  print_vector particle.velocity;
  Printf.printf " |]"

let print_system system =
  Printf.printf "[|\n";
  Array.iteri
    (fun i particle ->
      if i > 0 then Printf.printf ";\n";
      print_particle particle)
    system.particles;
  Printf.printf "\n|]\n"

let run ?(init = "uniform") ?(seed = 0) ?(project_velocity = true) n steps =
  let rng = Random.State.make [| seed |] in
  let system = create n in
  (match init with
   | "uniform" -> random_uniform ~rng system
   | "cube" -> random_cube ~rng system
   | "angles" -> random_angles ~rng system
   | "spiral" -> spiral system
   | _ -> invalid_arg "Thomson.run: unknown initializer");
  let result =
    evolve ~project_velocity default_parameters system steps
  in
  show result.best;
  print_system result.best;
  Printf.printf "seed = %d\n" seed;
  Printf.printf "initial Ep = %.17g\n" result.initial_energy;
  Printf.printf "final Ep = %.17g\n" result.final_energy;
  Printf.printf "best Ep = %.17g\n" result.best_energy;
  Printf.printf "min distance = %.17g\n" (min_distance result.best);
  (result.initial_energy, result.best_energy)

let lancer nombre tentatives = run nombre tentatives

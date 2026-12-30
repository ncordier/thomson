open Simulation

type algorithm = Euler | Multistart

type output_format = Text | Json | Csv

type config = {
  n : int;
  steps : int;
  init : string;
  seed : int;
  algorithm : algorithm;
  restarts : int;
  headless : bool;
  format : output_format;
  params : parameters;
  project_velocity : bool;
  step_size : float;
  tolerance : float;
}

let usage () =
  print_endline
    "usage: thomson [options] [n>=1] [steps>=0] [uniform|cube|angles|spiral]\n\
     options:\n\
    \  --seed INT              random seed (recorded in every output format)\n\
    \  --headless              do not open the graphics window\n\
    \  --format FORMAT         text, json, or csv (default: text)\n\
    \  --method METHOD         euler or multistart (default: euler)\n\
    \  --restarts INT          starts for multistart (default: 1)\n\
    \  --coulomb-k FLOAT       Coulomb constant (default: 0.1)\n\
    \  --friction FLOAT        linear friction (default: 0.1)\n\
    \  --dt FLOAT              Euler time step (default: 0.1)\n\
    \  --historical-integrator retain radial velocity components\n\
    \  --line-search-step FLOAT initial multistart step (default: 0.1)\n\
    \  --tolerance FLOAT       multistart gradient tolerance (default: 1e-8)"

let fail message =
  prerr_endline ("Error: " ^ message);
  exit 2

let parse_int name value =
  match int_of_string_opt value with
  | Some parsed -> parsed
  | None -> fail ("invalid " ^ name ^ ": " ^ value)

let parse_float name value =
  match float_of_string_opt value with
  | Some parsed when is_finite parsed -> parsed
  | _ -> fail ("invalid " ^ name ^ ": " ^ value)

let parse_format = function
  | "text" -> Text
  | "json" -> Json
  | "csv" -> Csv
  | value -> fail ("unknown format: " ^ value)

let parse_algorithm = function
  | "euler" -> Euler
  | "multistart" -> Multistart
  | value -> fail ("unknown method: " ^ value)

let parse argv =
  let positional = ref [] in
  let seed = ref None in
  let headless = ref false in
  let format = ref Text in
  let algorithm = ref Euler in
  let restarts = ref 1 in
  let coulomb_k = ref default_parameters.coulomb_k in
  let friction = ref default_parameters.friction in
  let dt = ref default_parameters.dt in
  let project_velocity = ref true in
  let step_size = ref 0.1 in
  let tolerance = ref 1e-8 in
  let index = ref 1 in
  let next_value option =
    incr index;
    if !index >= Array.length argv then fail (option ^ " requires a value");
    argv.(!index)
  in
  while !index < Array.length argv do
    (match argv.(!index) with
     | "--help" -> usage (); exit 0
     | "--headless" -> headless := true
     | "--historical-integrator" -> project_velocity := false
     | "--seed" -> seed := Some (parse_int "seed" (next_value "--seed"))
     | "--format" -> format := parse_format (next_value "--format")
     | "--method" -> algorithm := parse_algorithm (next_value "--method")
     | "--restarts" ->
         restarts := parse_int "restarts" (next_value "--restarts")
     | "--coulomb-k" ->
         coulomb_k := parse_float "coulomb-k" (next_value "--coulomb-k")
     | "--friction" ->
         friction := parse_float "friction" (next_value "--friction")
     | "--dt" -> dt := parse_float "dt" (next_value "--dt")
     | "--line-search-step" ->
         step_size := parse_float "line-search-step" (next_value "--line-search-step")
     | "--tolerance" ->
         tolerance := parse_float "tolerance" (next_value "--tolerance")
     | value when String.length value > 0 && value.[0] = '-' ->
         fail ("unknown option: " ^ value)
     | value -> positional := value :: !positional);
    incr index
  done;
  let n, steps, init =
    match List.rev !positional with
    | [] -> 20, 1000, "uniform"
    | [ n ] -> parse_int "n" n, 1000, "uniform"
    | [ n; steps ] ->
        parse_int "n" n, parse_int "steps" steps, "uniform"
    | [ n; steps; init ] ->
        parse_int "n" n, parse_int "steps" steps, init
    | _ -> fail "too many positional arguments"
  in
  if n < 1 then fail "n must be at least 1";
  if steps < 0 then fail "steps must be nonnegative";
  if not (List.mem init [ "uniform"; "cube"; "angles"; "spiral" ]) then
    fail ("unknown initializer: " ^ init);
  if !restarts < 1 then fail "restarts must be positive";
  if !algorithm = Euler && !restarts <> 1 then
    fail "--restarts requires --method multistart";
  if !coulomb_k < 0. then fail "coulomb-k must be nonnegative";
  if !friction < 0. then fail "friction must be nonnegative";
  if !dt <= 0. then fail "dt must be positive";
  if !step_size <= 0. then fail "line-search-step must be positive";
  if !tolerance <= 0. then fail "tolerance must be positive";
  let seed =
    match !seed with
    | Some value ->
        if value < 0 then fail "seed must be nonnegative";
        value
    | None ->
        Random.self_init ();
        Random.int 1_000_000_000
  in
  { n = n;
    steps = steps;
    init = init;
    seed = seed;
    algorithm = !algorithm;
    restarts = !restarts;
    headless = !headless;
    format = !format;
    params = { coulomb_k = !coulomb_k; friction = !friction; dt = !dt };
    project_velocity = !project_velocity;
    step_size = !step_size;
    tolerance = !tolerance }

let initialize config rng system =
  match config.init with
  | "uniform" -> random_uniform ~rng system
  | "cube" -> random_cube ~rng system
  | "angles" -> random_angles ~rng system
  | "spiral" -> spiral system
  | _ -> invalid_arg "Cli.initialize: unknown initializer"

let execute config =
  let rng = Random.State.make [| config.seed |] in
  match config.algorithm with
  | Euler ->
      let system = create config.n in
      initialize config rng system;
      evolve ~project_velocity:config.project_velocity
        config.params system config.steps
  | Multistart ->
      Optimizer.multistart ~step_size:config.step_size ~tolerance:config.tolerance
        ~rng ~restarts:config.restarts config.n config.steps (initialize config)

let execute_or_report config =
  try execute config with
  | Invalid_argument message -> fail message

let algorithm_name = function
  | Euler -> "euler"
  | Multistart -> "multistart"

let number value =
  if is_finite value then Printf.sprintf "%.17g" value else "null"

let csv_number value =
  if is_finite value then Printf.sprintf "%.17g" value else ""

let bool_string value = if value then "true" else "false"

let print_json config result =
  Printf.printf "{\n";
  Printf.printf "  \"method\": \"%s\",\n" (algorithm_name config.algorithm);
  Printf.printf "  \"seed\": %d,\n" config.seed;
  Printf.printf "  \"n\": %d,\n" config.n;
  Printf.printf "  \"steps\": %d,\n" config.steps;
  Printf.printf "  \"init\": \"%s\",\n" config.init;
  Printf.printf "  \"restarts\": %d,\n" config.restarts;
  Printf.printf "  \"project_velocity\": %s,\n"
    (bool_string config.project_velocity);
  Printf.printf
    "  \"parameters\": {\"coulomb_k\": %s, \"friction\": %s, \"dt\": %s},\n"
    (number config.params.coulomb_k) (number config.params.friction)
    (number config.params.dt);
  Printf.printf "  \"line_search_step\": %s,\n" (number config.step_size);
  Printf.printf "  \"tolerance\": %s,\n" (number config.tolerance);
  Printf.printf "  \"initial_energy\": %s,\n" (number result.initial_energy);
  Printf.printf "  \"final_energy\": %s,\n" (number result.final_energy);
  Printf.printf "  \"best_energy\": %s,\n" (number result.best_energy);
  Printf.printf "  \"min_distance\": %s,\n"
    (number (min_distance result.best));
  Printf.printf "  \"best\": [\n";
  Array.iteri
    (fun i particle ->
      let p = particle.position in
      let v = particle.velocity in
      Printf.printf
        "    {\"position\": [%s, %s, %s], \"velocity\": [%s, %s, %s]}%s\n"
        (number p.(0)) (number p.(1)) (number p.(2))
        (number v.(0)) (number v.(1)) (number v.(2))
        (if i + 1 = config.n then "" else ","))
    result.best.particles;
  Printf.printf "  ]\n}\n"

let print_csv config result =
  print_endline
    "method,seed,n,steps,init,restarts,project_velocity,coulomb_k,friction,dt,line_search_step,tolerance,initial_energy,final_energy,best_energy,min_distance,particle,px,py,pz,vx,vy,vz";
  let distance = min_distance result.best in
  Array.iteri
    (fun i particle ->
      let p = particle.position in
      let v = particle.velocity in
      Printf.printf
        "%s,%d,%d,%d,%s,%d,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%d,%s,%s,%s,%s,%s,%s\n"
        (algorithm_name config.algorithm) config.seed config.n config.steps
        config.init config.restarts (bool_string config.project_velocity)
        (csv_number config.params.coulomb_k) (csv_number config.params.friction)
        (csv_number config.params.dt) (csv_number config.step_size)
        (csv_number config.tolerance) (csv_number result.initial_energy)
        (csv_number result.final_energy) (csv_number result.best_energy)
        (csv_number distance) i
        (csv_number p.(0)) (csv_number p.(1)) (csv_number p.(2))
        (csv_number v.(0)) (csv_number v.(1)) (csv_number v.(2)))
    result.best.particles

let print_vector vector =
  Printf.printf "[| ";
  Array.iteri
    (fun i value ->
      if i > 0 then Printf.printf "; ";
      Printf.printf "%.17g" value)
    vector;
  Printf.printf " |]"

let print_text config result =
  Printf.printf "method = %s\n" (algorithm_name config.algorithm);
  Printf.printf "seed = %d\n" config.seed;
  Printf.printf "initial Ep = %.17g\n" result.initial_energy;
  Printf.printf "final Ep = %.17g\n" result.final_energy;
  Printf.printf "best Ep = %.17g\n" result.best_energy;
  Printf.printf "min distance = %.17g\n" (min_distance result.best);
  print_endline "best configuration:";
  Array.iteri
    (fun i particle ->
      Printf.printf "%d " i;
      print_vector particle.position;
      Printf.printf " ";
      print_vector particle.velocity;
      print_newline ())
    result.best.particles

let print_result config result =
  match config.format with
  | Text -> print_text config result
  | Json -> print_json config result
  | Csv -> print_csv config result

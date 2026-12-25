let parse_int name value =
  match int_of_string_opt value with
  | Some parsed -> parsed
  | None ->
      Printf.eprintf "Invalid %s: %s\n" name value;
      exit 2

let () =
  let n =
    if Array.length Sys.argv > 1 then parse_int "n" Sys.argv.(1) else 20
  in
  let steps =
    if Array.length Sys.argv > 2 then parse_int "steps" Sys.argv.(2)
    else 1000
  in
  let init =
    if Array.length Sys.argv > 3 then Sys.argv.(3) else "uniform"
  in
  let valid_init = List.mem init [ "uniform"; "cube"; "angles"; "spiral" ] in
  if n < 1 || steps < 0 || not valid_init then begin
    prerr_endline
      "usage: thomson.exe [n>=1] [steps>=0] [uniform|cube|angles|spiral]";
    exit 2
  end;
  ignore (Thomson.run ~init n steps)

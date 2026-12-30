let () =
  let config = Cli.parse Sys.argv in
  let result = Cli.execute_or_report config in
  Cli.print_result config result

(** The pieces of text that the reports share.  See [report.mli]. *)

let count n word =
  if n = 1 then
    Printf.sprintf "%d %s" n word
  else
    Printf.sprintf "%d %ss" n word

let section ?files name lines =
  let files = Option.value files ~default:(List.length lines) in
  Printf.sprintf "%s (%s)\n" name (count files "file")
  ^ String.concat "" (List.map (Printf.sprintf "  %s\n") lines)

let ambiguous_line subject candidates =
  subject ^ ": " ^ Candidates.to_string candidates

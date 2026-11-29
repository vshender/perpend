(** The [files] command.  See [files.mli]. *)

open Perpend_core
open Perpend_manifest
open Perpend_engine

(** [equal_verdict a b] is [true] iff [a] and [b] are the same verdict: the
    same module, or both [Unattributed], or both [Ambiguous] with the same
    candidates.  The candidates of a verdict are in the order of the manifest,
    so the same candidates always make the same list, and the two lists are
    compared element by element. *)
let equal_verdict (a : Attribution.verdict) (b : Attribution.verdict) =
  match a, b with
  | Module a, Module b         -> Manifest.Id.equal a b
  | Unattributed, Unattributed -> true
  | Ambiguous a, Ambiguous b   ->
    List.equal
      (fun (p, i) (q, j) -> Glob.equal p q && Manifest.Id.equal i j)
      a b
  | (Module _ | Unattributed | Ambiguous _), _ -> false

(** [directories path] is the directories that hold [path], from the top one
    down, each without a final ['/']: for [a/b/c.py], [a] and [a/b].  A file at
    the top level has none. *)
let directories path =
  (* [directories_aux parent segments] is the directories under [parent] that
     hold a file, from the top one down.  [segments] is the part of the path
     of this file that is under the directory [parent]; [parent] is [""] at
     the top level. *)
  let rec directories_aux parent = function
    | [] | [_]        -> []
    | segment :: rest ->
      let directory =
        if parent = "" then segment else parent ^ "/" ^ segment
      in
      directory :: directories_aux directory rest
  in
  directories_aux "" (Path.segments path)

(** What the files under a directory, at any depth, have in common. *)
type contents =
  | Uniform of Attribution.verdict * int
  (** All the files have this verdict; the number says how many files there
      are. *)
  | Mixed
  (** The files have several verdicts. *)

(** [directory_contents verdicts] is a hash table that gives, for every
    directory that holds a path of [verdicts], the [contents] of the files
    under it.  [verdicts] is a list of paths, each with its verdict. *)
let directory_contents verdicts =
  let table = Hashtbl.create 64 in
  verdicts |> List.iter
    (fun (path, verdict) ->
       directories path |> List.iter
         (fun directory ->
            let updated =
              match Hashtbl.find_opt table directory with
              | None ->
                Uniform (verdict, 1)
              | Some (Uniform (v, n)) when equal_verdict v verdict ->
                Uniform (v, n + 1)
              | Some (Uniform _ | Mixed) ->
                Mixed
            in
            Hashtbl.replace table directory updated));
  table

(** A line of a section. *)
type entry =
  | File of Path.t
  (** A file. *)
  | Directory of string * int
  (** A folded directory, without a final ['/'], and the number of the files
      under it. *)

(** [entries ~expand verdicts] is the lines for [verdicts], a list of paths,
    each with its verdict.  Each line comes with the verdict of its files, and
    the lines are in the order of [verdicts].  With [~expand:true] every path
    is a line.  Otherwise the directories are folded, as [files.mli] says: a
    folded directory is one line, at the place of the first of its files, and
    a path that is not under a folded directory is a line. *)
let entries ~expand verdicts =
  if expand then
    List.map (fun (path, verdict) -> (File path, verdict)) verdicts
  else begin
    let contents = directory_contents verdicts
    and seen = Hashtbl.create 64 in
    verdicts |> List.filter_map
      (fun (path, verdict) ->
         (* A directory inside a directory with [Uniform] contents has
            [Uniform] contents too, so only the first such directory from the
            top can be folded. *)
         let uniform =
           directories path |> List.find_map
             (fun directory ->
                match Hashtbl.find contents directory with
                | Uniform (_, n) -> Some (directory, n)
                | Mixed          -> None)
         in
         match uniform with
         | Some (directory, n) when n >= 2 ->
           if Hashtbl.mem seen directory then
             None
           else begin
             Hashtbl.add seen directory ();
             Some (Directory (directory, n), verdict)
           end
         | Some _ | None -> Some (File path, verdict))
  end

(** [line entry verdict] is the text of [entry], whose files have [verdict]:
    the path of a file, or the path of a directory with a final ['/'] and the
    number of its files in parentheses; then, when the verdict is [Ambiguous],
    a colon and the candidates, as [Report.ambiguous_line] prints them. *)
let line entry (verdict : Attribution.verdict) =
  let name =
    match entry with
    | File path                -> Path.to_string path
    | Directory (directory, n) ->
      Printf.sprintf "%s/ (%s)" directory (Report.count n "file")
  in
  match verdict with
  | Module _ | Unattributed -> name
  | Ambiguous candidates    -> Report.ambiguous_line name candidates

let report ~expand (manifest : Manifest.t) paths =
  let attribution = Attribution.create manifest in
  let verdicts =
    List.map (fun path -> (path, Attribution.of_path attribution path)) paths
  in
  let entries = entries ~expand verdicts in

  (* [count belongs] is the number of files whose verdict satisfies
     [belongs]. *)
  let count belongs =
    List.length (List.filter (fun (_, verdict) -> belongs verdict) verdicts)
  in

  (* [section name belongs] is the section [name]: a header with the number
     of the files whose verdict satisfies [belongs], then the lines of these
     files. *)
  let section name belongs =
    Report.section ~files:(count belongs) name
      (entries |> List.filter_map
         (fun (entry, verdict) ->
            if belongs verdict then Some (line entry verdict) else None))
  in

  (* [of_module m verdict] is [true] iff [verdict] gives a file to [m]. *)
  let of_module (m : Manifest.Module.t) : Attribution.verdict -> bool =
    function
    | Module id                  -> Manifest.Id.equal id m.id
    | Unattributed | Ambiguous _ -> false

  (* [unattributed verdict] is [true] iff [verdict] is [Unattributed]. *)
  and unattributed : Attribution.verdict -> bool = function
    | Unattributed           -> true
    | Module _ | Ambiguous _ -> false

  (* [ambiguous verdict] is [true] iff [verdict] is [Ambiguous]. *)
  and ambiguous : Attribution.verdict -> bool = function
    | Ambiguous _             -> true
    | Module _ | Unattributed -> false
  in

  let modules =
    List.filter
      (fun (m : Manifest.Module.t) ->
         match m.contents with
         | Paths _    -> true
         | Packages _ -> false)
      manifest.modules
  and summary =
    Printf.sprintf "%s, %d unattributed, %d ambiguous\n"
      (Report.count (List.length verdicts) "file")
      (count unattributed)
      (count ambiguous)
  in
  String.concat "\n"
    (List.map
       (fun (m : Manifest.Module.t) ->
          section (Manifest.Id.to_string m.id) (of_module m))
       modules
     @
     [
       section "unattributed" unattributed;
       section "ambiguous" ambiguous;
       summary;
     ])

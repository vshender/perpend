(** Tests for [Files]. *)

open Perpend_core
open Perpend_manifest
open Perpend_cli


(** {1 Test helpers} *)

(** [path s] is the path [s]. *)
let path s =
  Result.get_ok (Path.of_string s)

(** The manifest for every case: a place, a nested place, cross-cutting
    patterns of two modules, which compete on CSS files under [__tests__] and
    under [spec], and an external module, which gets no section. *)
let manifest =
  let text =
    String.concat "\n" [
      "version: 1";
      "modules:";
      "  core:   {paths: ['src/core/**']}";
      "  db:     {paths: ['src/core/db/**']}";
      "  tests:  {paths: ['**/__tests__/**', '**/spec/**']}";
      "  styles: {paths: ['**/*.css']}";
      "  orm:    {external: [sqlalchemy]}";
    ]
  in
  match Manifest.of_string text with
  | Ok manifest -> manifest
  | Error e     -> failwith (Manifest.error_to_string e)


(** {1 Reports} *)

(** Test cases for [Files.report]: each names the value of [expand], the paths
    and the expected text, given as lines. *)
let report_tests =
  let open Alcotest in
  let report_test name ~expand paths expected =
    test_case
      name
      `Quick
      (fun () ->
         check string "report"
           (String.concat "\n" expected ^ "\n")
           (Files.report ~expand manifest (List.map path paths)))
  in [
    report_test "no file: every section is empty"
      ~expand:false
      []
      [
        "core (0 files)";
        "";
        "db (0 files)";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (0 files)";
        "";
        "ambiguous (0 files)";
        "";
        "0 files, 0 unattributed, 0 ambiguous";
      ];
    report_test "expand: every file is a line, in the order given"
      ~expand:true
      [
        "src/core/db/b.py";
        "LICENSE";
        "src/core/__tests__/a.css";
        "src/core/b.py";
        "src/core/db/a.py";
        "src/core/a.py";
        "src/__tests__/b.css";
      ]
      [
        "core (2 files)";
        "  src/core/b.py";
        "  src/core/a.py";
        "";
        "db (2 files)";
        "  src/core/db/b.py";
        "  src/core/db/a.py";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (1 file)";
        "  LICENSE";
        "";
        "ambiguous (2 files)";
        "  src/core/__tests__/a.css: **/__tests__/** (tests), **/*.css (styles)";
        "  src/__tests__/b.css: **/__tests__/** (tests), **/*.css (styles)";
        "";
        "7 files, 1 unattributed, 2 ambiguous";
      ];
    report_test
      "a directory with files of two modules is not folded, a directory under \
       it with files of one module is folded"
      ~expand:false
      [
        "src/core/a.py";
        "src/core/db/a.py";
        "src/core/db/b.py";
      ]
      [
        "core (1 file)";
        "  src/core/a.py";
        "";
        "db (2 files)";
        "  src/core/db/ (2 files)";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (0 files)";
        "";
        "ambiguous (0 files)";
        "";
        "3 files, 0 unattributed, 0 ambiguous";
      ];
    report_test
      "a directory with files of two kinds of verdicts is not folded"
      ~expand:false
      [
        "src/core/a.py";
        "src/notes.txt";
        "web/__tests__/a.css";
        "web/notes.txt";
      ]
      [
        "core (1 file)";
        "  src/core/a.py";
        "";
        "db (0 files)";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (2 files)";
        "  src/notes.txt";
        "  web/notes.txt";
        "";
        "ambiguous (1 file)";
        "  web/__tests__/a.css: **/__tests__/** (tests), **/*.css (styles)";
        "";
        "4 files, 2 unattributed, 1 ambiguous";
      ];
    report_test "a directory inside a folded directory has no line of its own"
      ~expand:false
      [
        "src/core/a.py";
        "src/core/x/b.py";
        "src/core/x/c.py";
      ]
      [
        "core (3 files)";
        "  src/ (3 files)";
        "";
        "db (0 files)";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (0 files)";
        "";
        "ambiguous (0 files)";
        "";
        "3 files, 0 unattributed, 0 ambiguous";
      ];
    report_test "a directory with one file is not folded"
      ~expand:false
      [
        "src/core/db/a.py";
      ]
      [
        "core (0 files)";
        "";
        "db (1 file)";
        "  src/core/db/a.py";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (0 files)";
        "";
        "ambiguous (0 files)";
        "";
        "1 file, 0 unattributed, 0 ambiguous";
      ];
    report_test
      "unattributed: each directory is folded at the place of its first file, \
       a file at the top level is a line"
      ~expand:false
      [
        "LICENSE";
        "vendor/a.js";
        "Makefile";
        "vendor-old/c.js";
        "vendor/lib/b.js";
        "vendor-old/d.js";
      ]
      [
        "core (0 files)";
        "";
        "db (0 files)";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (6 files)";
        "  LICENSE";
        "  vendor/ (2 files)";
        "  Makefile";
        "  vendor-old/ (2 files)";
        "";
        "ambiguous (0 files)";
        "";
        "6 files, 6 unattributed, 0 ambiguous";
      ];
    report_test
      "ambiguous: a directory is folded when the candidates are the same, \
       and its line has them"
      ~expand:false
      [
        "web/__tests__/a.css";
        "web/__tests__/b.css";
      ]
      [
        "core (0 files)";
        "";
        "db (0 files)";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (0 files)";
        "";
        "ambiguous (2 files)";
        "  web/ (2 files): **/__tests__/** (tests), **/*.css (styles)";
        "";
        "2 files, 0 unattributed, 2 ambiguous";
      ];
    report_test
      "ambiguous: a directory is not folded when the candidates differ"
      ~expand:false
      [
        "web/__tests__/a.css";
        "web/spec/b.css";
      ]
      [
        "core (0 files)";
        "";
        "db (0 files)";
        "";
        "tests (0 files)";
        "";
        "styles (0 files)";
        "";
        "unattributed (0 files)";
        "";
        "ambiguous (2 files)";
        "  web/__tests__/a.css: **/__tests__/** (tests), **/*.css (styles)";
        "  web/spec/b.css: **/spec/** (tests), **/*.css (styles)";
        "";
        "2 files, 0 unattributed, 2 ambiguous";
      ];
  ]


(** {1 Test runner} *)

let () =
  Alcotest.run ~compact:true "Files" [
    ("report", report_tests);
  ]

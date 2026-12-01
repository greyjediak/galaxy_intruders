## Working in Vivado

### Adding a new design file
1. In Vivado, go to **File > Add Sources > Add or create design sources > Create File**.
2. Choose **SystemVerilog**, give the file a name, and leave the location as **<Local to Project>**.
3. The file is saved in `FinalProject.srcs/sources_1/new/`, so git will see it. Commit the new `.sv` file **and** `FinalProject.xpr`, because the `.xpr` is how Vivado knows the file belongs to the project.

If you add a file that already exists somewhere else on your computer, check **Copy sources into project**. Otherwise it stays outside the repo and nobody else gets it.

Constraints (`.xdc`) and simulation (testbench) files work the same way. Use **Add or create constraints** or **Add or create simulation sources** instead.

### If `FinalProject.xpr` has a merge conflict
Git says there's a conflict when two people changed the same part of a file. This happens with the `.xpr` when two people add files to the project at the same time. The easiest fix:
1. Keep the version from `main`: `git checkout --theirs FinalProject.xpr`
2. Open the project in Vivado and re-add your own files with **Add Sources** (choose the existing file this time).
3. Commit the fixed `.xpr`.

---
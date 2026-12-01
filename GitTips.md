## First-Time Setup
You only do this once per computer.

### 1. Install the tools
1. **Git:** Download it from https://git-scm.com/downloads and keep the default options in the installer.
2. **VS Code** (optional, but these instructions use it): https://code.visualstudio.com/
3. **Vivado 2025.2:** Download it from the AMD/Xilinx site. The free "Vivado ML Standard" edition works. Use **2025.2**, because other versions may ask to upgrade the project and that change can break things for everyone else.
4. **Basys3 board files:** Open Vivado, then go to **Tools > Vivado Store > Boards**. Search for **Basys3** and click Install. Without these, Vivado will warn about a missing board when you open the project.

### 2. Set up GitHub access
1. Make a GitHub account at https://github.com if you don't have one.
2. Send your GitHub username to the repo owner so they can add you as a collaborator. Then accept the email invite. You can't push changes until you accept it.
3. Tell git who you are. Open a terminal and run these two commands once, using the same email as your GitHub account:
   ```
   git config --global user.name "Your Name"
   git config --global user.email "you@example.com"
   ```
   The first time you push, a browser window will pop up asking you to sign in to GitHub. That's normal.

### 3. Get the code (clone the repo)
"Cloning" downloads the repo to your computer, already connected to GitHub. You do **not** need to run `git init`.

1. In File Explorer, pick the folder where you want the project to live, for example `C:\Documents\ECE580`.
   - Tip: Vivado sometimes has trouble with long folder paths or paths with spaces. A short path is safest.
2. In VS Code, go to **File > Open Folder** and open that folder.
3. Open a terminal with **Ctrl + `** (the backtick key, under Esc).
4. Run:
   ```
   git clone https://github.com/greyjediak/galaxy_intruders.git
   cd galaxy_intruders
   ```
   This creates a `galaxy_intruders` folder with everything inside it. From now on, run all git commands from inside this folder.

### 4. Open the project in Vivado
1. Open Vivado and click **Open Project**.
2. Go to your `galaxy_intruders` folder and select **FinalProject.xpr**.
3. Vivado rebuilds its working folders the first time. That's expected.

---

## Everyday Workflow

### Branches
A branch is your own copy of the code where you can make changes without affecting anyone else. **Never work directly on `main`.**

Before you start a new task, get the latest `main`, then make a branch from it:
```
git checkout main
git pull origin main
git checkout -b your-branch-name
```
Replace `your-branch-name` with something short that describes the work, like `vga-sync` or `alien-movement`. Don't type the `< >` brackets.

To see which branch you're on and what has changed, run:
```
git status
```

### Saving and pushing your changes
```
git status                          // see what changed
git add path/to/file.sv             // stage the files you want to save
git commit -m "describe what you did"
git push origin your-branch-name
```
`git add .` stages everything at once. It's fine to use, but run `git status` first so you don't commit something by accident.

### Getting your changes into main (pull request)
1. After you push, go to the repo on GitHub. You'll see a **Compare & pull request** button. Click it.
2. Write a short description of what you changed and click **Create pull request**.
3. A teammate looks it over and clicks **Merge**. Your changes are now in `main`.

### Staying up to date
Other people's changes don't show up on your computer automatically. `git status` won't download them either. To get them:
```
git checkout main
git pull origin main
git checkout your-branch-name
git merge main
```
**Close Vivado before you pull, merge, or switch branches.** Vivado keeps `FinalProject.xpr` open and can save its own copy over the changes git just made.

## Altering the .gitignore
`.gitignore` lists files and folders that git should never track. Add one pattern per line:
```
foldername/        // ignore a whole folder
*.ext              // ignore every file ending in .ext
```
Git only ignores files it isn't already tracking. If a file is already committed, it stays tracked after you add it to `.gitignore`.

Built bitstreams (`.bit`) are ignored right now. To share one, remove the `*.bit` line from `.gitignore` first.


---

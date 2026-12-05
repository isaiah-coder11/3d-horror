# 3d-horror
3D Horror
A horror game set on a deteriorating spaceship.

Current Goals:

Player movement
First room
Hull stability system

## Play in the browser

The game is exported to WebAssembly and published to GitHub Pages on every push
to `main`:

**https://isaiah-coder11.github.io/3d-horror/**

Click the page first so it takes the keyboard, then use WASD, the mouse, E to
interact and Shift to sprint. The first load pulls the engine down as a large
WebAssembly file, so give it a few seconds.

One-time setup: in the repository, Settings → Pages → Build and deployment →
Source: **GitHub Actions**. The workflow in `.github/workflows/pages.yml` does
the rest on the next push.

The build is single-threaded on purpose: a threaded Godot build needs
`COOP`/`COEP` headers, and GitHub Pages cannot send them. It needs no other
configuration and no server code.

### Run it locally in a browser

1. Install the Godot 4.7.2 export templates (Editor → Manage Export Templates).
2. Project → Export → **Web** → Export Project, and save into `build/index.html`
   (`build/` is ignored by git).
3. Serve that folder over HTTP — opening the file directly will not work:

   ```bash
   python3 -m http.server 8000 --directory build
   ```

4. Open <http://localhost:8000>.

### Play it on the desktop

Open `project.godot` in Godot 4.7 and press F5.

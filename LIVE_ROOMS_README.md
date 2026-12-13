# Grid Clash 3D — Live Online Rooms Guide

Your exported Pillowfort game is a **Godot 4.5** project. Live online rooms have been wired directly into the game using Godot's built-in `WebSocketPeer` (works on Desktop, Android, iOS, and Web/HTML5 exports) alongside a lightweight Node.js room server in `server/`.

## What Was Added
- `scripts/network_manager.gd` (Autoload `NetworkManager`): Handles WebSocket connections, room creation, joining by 5-character room code, move relaying, and rematch sync.
- `scripts/setup_menu.gd`: Added **Local Play** vs **Live Online Room** tabs, Name + Server URL inputs (saved automatically), **Create Live Room**, **Join Room**, and a live **Lobby** roster with one-click **Copy Code**.
- `scripts/main.gd`, `scripts/hud.gd`, `scripts/game_over.gd`: Enforces per-player online turns, shows the active Room Code pill + player names in the HUD, runs AI turns authoritatively on the host, converts disconnected guests to AI mid-match so games never freeze, and supports host-triggered **Rematch Room**.
- `server/server.js` + `server/package.json`: Lightweight WebSocket room server with HTTP health check (`GET /`).

## 1. Test Locally (2 Minutes)
1. Start the room server:
   ```bash
   cd server
   npm install
   npm start
   ```
   The server listens on `ws://localhost:8080`.
2. Open `project.godot` in **Godot 4.5** (download from https://godotengine.org).
3. Run 2 instances (in Godot: **Debug → Customize Run Instances → 2**), or run 1 in Godot + export to Web/Desktop.
4. In both windows, switch to **Live Online Room**:
   - Window 1: Pick 2–4 players, Human/AI slots, and board size → click **CREATE LIVE ROOM** → click **Copy Code**.
   - Window 2: Paste the code → click **JOIN ROOM**.
   - Window 1: Click **START LIVE MATCH**.

## 2. Play Online with Friends (Free Cloud Hosting)
1. **Deploy the Room Server (`server/`):**
   - Push `server/` to GitHub and create a free **Web Service** on **Render** (or **Railway** / **Fly.io**):
     - Root Directory: `server`
     - Build Command: `npm install`
     - Start Command: `npm start`
   - Copy your deployed URL and replace `https://` with `wss://` (for example: `wss://grid-clash-rooms.onrender.com`).
2. **Export the Game in Godot 4.5:**
   - Go to **Project → Export** and export to **Web (HTML5)** (host free on itch.io, Netlify, or Vercel) or **Windows / Android**.
3. **Connect & Play:**
   - Enter your `wss://...` server URL once in the **Live Online Room** tab (it saves automatically), create a room, and share the 5-character room code with friends!

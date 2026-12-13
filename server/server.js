const http = require("http");
const { WebSocketServer, WebSocket } = require("ws");

const PORT = Number(process.env.PORT) || 8080;
const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

// roomCode -> room object
const rooms = new Map();

function generateRoomCode() {
  for (let attempt = 0; attempt < 50; attempt++) {
    let code = "";
    for (let i = 0; i < 5; i++) {
      code += CODE_CHARS[Math.floor(Math.random() * CODE_CHARS.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return Math.random().toString(36).slice(2, 7).toUpperCase();
}

function clampInt(val, min, max, fallback) {
  const n = Number.parseInt(val, 10);
  if (Number.isNaN(n)) return fallback;
  return Math.max(min, Math.min(max, n));
}

function safeSend(ws, obj) {
  if (ws && ws.readyState === WebSocket.OPEN) {
    ws.send(JSON.stringify(obj));
  }
}

function serializeRoom(room) {
  return {
    code: room.code,
    player_count: room.playerCount,
    board_rows: room.boardRows,
    board_cols: room.boardCols,
    started: room.started,
    slots: room.slots.map((s, idx) => ({
      slot: idx,
      type: s.type,
      connected: Boolean(s.ws),
      name: s.name || "",
      is_host: idx === 0,
    })),
  };
}

function broadcastRoomState(room, type = "room_state") {
  const roomPayload = serializeRoom(room);
  for (let i = 0; i < room.slots.length; i++) {
    const slot = room.slots[i];
    if (slot.ws) {
      safeSend(slot.ws, {
        type,
        your_slot: i,
        room: roomPayload,
      });
    }
  }
}

function broadcastToRoom(room, obj) {
  for (const slot of room.slots) {
    if (slot.ws) safeSend(slot.ws, obj);
  }
}

function removeClientFromRoom(ws) {
  const code = ws._roomCode;
  if (!code || !rooms.has(code)) return;

  const room = rooms.get(code);
  const slotIdx = ws._slotIdx;
  ws._roomCode = null;
  ws._slotIdx = -1;

  if (slotIdx === 0) {
    // Host left -> close the room and notify all guests
    for (let i = 1; i < room.slots.length; i++) {
      const guest = room.slots[i];
      if (guest.ws) {
        safeSend(guest.ws, {
          type: "room_closed",
          message: "Host closed the room.",
        });
        guest.ws._roomCode = null;
        guest.ws._slotIdx = -1;
      }
    }
    rooms.delete(code);
    return;
  }

  if (slotIdx > 0 && slotIdx < room.slots.length) {
    const slot = room.slots[slotIdx];
    const leftName = slot.name || `P${slotIdx + 1}`;
    slot.ws = null;
    if (room.started) {
      // Mid-match disconnect: convert slot to AI so the match never stalls
      slot.type = "ai";
      slot.name = "AI";
      broadcastRoomState(room, "room_state");
      broadcastToRoom(room, {
        type: "notice",
        message: `${leftName} disconnected — AI took over P${slotIdx + 1}.`,
      });
    } else {
      // Lobby disconnect: reopen the human slot
      slot.name = "";
      broadcastRoomState(room, "room_state");
    }
  }
}

const server = http.createServer((req, res) => {
  res.writeHead(200, { "Content-Type": "application/json" });
  res.end(
    JSON.stringify({
      status: "ok",
      game: "Grid Clash 3D",
      active_rooms: rooms.size,
    })
  );
});

const wss = new WebSocketServer({ server });

wss.on("connection", (ws) => {
  ws._roomCode = null;
  ws._slotIdx = -1;
  ws.isAlive = true;

  ws.on("pong", () => {
    ws.isAlive = true;
  });

  ws.on("message", (raw) => {
    let msg;
    try {
      msg = JSON.parse(raw.toString("utf8"));
    } catch {
      safeSend(ws, { type: "error", message: "Invalid JSON payload." });
      return;
    }

    switch (msg.type) {
      case "create_room": {
        removeClientFromRoom(ws);

        const playerCount = clampInt(msg.player_count, 2, 4, 2);
        const boardRows = clampInt(msg.board_rows, 3, 10, 5);
        const boardCols = clampInt(msg.board_cols, 3, 10, 5);
        const aiList = Array.isArray(msg.is_ai_list) ? msg.is_ai_list : [];
        const hostName = String(msg.player_name || "Host").trim().slice(0, 18) || "Host";

        const code = generateRoomCode();
        const slots = [];
        for (let i = 0; i < playerCount; i++) {
          if (i === 0) {
            slots.push({ type: "human", name: hostName, ws });
          } else {
            const isAi = Boolean(aiList[i]);
            slots.push({ type: isAi ? "ai" : "human", name: isAi ? "AI" : "", ws: null });
          }
        }

        const room = {
          code,
          playerCount,
          boardRows,
          boardCols,
          started: false,
          claimedEdges: new Set(),
          slots,
        };
        rooms.set(code, room);
        ws._roomCode = code;
        ws._slotIdx = 0;

        broadcastRoomState(room, "room_state");
        break;
      }

      case "join_room": {
        removeClientFromRoom(ws);

        const code = String(msg.code || "").trim().toUpperCase();
        const playerName = String(msg.player_name || "Player").trim().slice(0, 18) || "Player";
        const room = rooms.get(code);

        if (!room) {
          safeSend(ws, { type: "error", message: `Room "${code}" was not found.` });
          return;
        }
        if (room.started) {
          safeSend(ws, { type: "error", message: `Room "${code}" has already started.` });
          return;
        }

        const openIdx = room.slots.findIndex((s) => s.type === "human" && !s.ws);
        if (openIdx === -1) {
          safeSend(ws, { type: "error", message: `Room "${code}" is full.` });
          return;
        }

        room.slots[openIdx].ws = ws;
        room.slots[openIdx].name = playerName;
        ws._roomCode = code;
        ws._slotIdx = openIdx;

        broadcastRoomState(room, "room_state");
        break;
      }

      case "start_match": {
        const room = rooms.get(ws._roomCode);
        if (!room || ws._slotIdx !== 0 || room.started) return;

        // Fill any open human slots with AI so the match never stalls
        for (let i = 1; i < room.slots.length; i++) {
          if (room.slots[i].type === "human" && !room.slots[i].ws) {
            room.slots[i].type = "ai";
            room.slots[i].name = "AI";
          }
        }

        room.started = true;
        room.claimedEdges.clear();
        broadcastRoomState(room, "match_started");
        break;
      }

      case "move": {
        const room = rooms.get(ws._roomCode);
        if (!room || !room.started) return;

        const slot = Number.parseInt(msg.slot, 10);
        const isH = Boolean(msg.h);
        const r = Number.parseInt(msg.r, 10);
        const c = Number.parseInt(msg.c, 10);

        if (slot < 0 || slot >= room.slots.length) return;
        const targetSlot = room.slots[slot];

        // Only the slot's owner (or host for AI slots) can submit moves for that slot
        const isOwner = ws._slotIdx === slot && targetSlot.type === "human";
        const isHostAi = ws._slotIdx === 0 && targetSlot.type === "ai";
        if (!isOwner && !isHostAi) return;

        const key = `${isH ? "h" : "v"}_${r}_${c}`;
        if (room.claimedEdges.has(key)) return;
        room.claimedEdges.add(key);

        broadcastToRoom(room, {
          type: "move",
          slot,
          h: isH,
          r,
          c,
        });
        break;
      }

      case "rematch": {
        const room = rooms.get(ws._roomCode);
        if (!room || ws._slotIdx !== 0) return;

        room.started = true;
        room.claimedEdges.clear();
        broadcastRoomState(room, "rematch");
        break;
      }

      case "leave_room": {
        removeClientFromRoom(ws);
        break;
      }

      default:
        break;
    }
  });

  ws.on("close", () => {
    removeClientFromRoom(ws);
  });
});

// Keep-alive heartbeat to clean up stale sockets on cloud hosts
const heartbeat = setInterval(() => {
  wss.clients.forEach((ws) => {
    if (!ws.isAlive) {
      ws.terminate();
      return;
    }
    ws.isAlive = false;
    ws.ping();
  });
}, 30000);

wss.on("close", () => clearInterval(heartbeat));

server.listen(PORT, () => {
  console.log(`Grid Clash 3D room server listening on port ${PORT}`);
});

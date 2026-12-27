export default async function(req: Request): Promise<Response> {
  const WIDTH = 42, TRACK_HEIGHT = 1800, VIEW_HEIGHT = 20, FPS = 15;
  const CLEAR = "\x1b[2J\x1b[H", HIDE = "\x1b[?25l", SHOW = "\x1b[?25h", RESET = "\x1b[0m";
  const COLORS = ["\x1b[31m", "\x1b[32m", "\x1b[33m", "\x1b[34m", "\x1b[35m", "\x1b[36m"];

  const obs = new Map<string, string>();
  for (let y = 4; y < TRACK_HEIGHT - 4; y += 3) {
    const off = (y % 6 === 4) ? 2 : 0;
    for (let x = 3 + off; x < WIDTH - 3; x += 4) {
      obs.set(`${x},${y}`, Math.random() > 0.85 ? "O" : "^");
    }
  }

  const marbles = COLORS.map((col, i) => ({
    id: i + 1, x: 6 + i * 5, y: 1, vx: Math.random() > 0.5 ? 1 : -1, col
  }));

  const encoder = new TextEncoder();
  let step = 0, winner: typeof marbles[0] | null = null;
  let timer: number;

  const stream = new ReadableStream({
    start(controller) {
      controller.enqueue(encoder.encode(HIDE));
      timer = setInterval(() => {
        step++;
        const leadY = Math.max(...marbles.map(m => m.y));

        for (const m of [...marbles].sort(() => Math.random() - 0.5)) {
          if (winner) break;
          const chance = (leadY - m.y) > 12 ? 0.55 : 0.22;
          if (Math.random() < chance) m.y++;
          m.x += m.vx;

          if (m.x <= 1) { m.x = 1; m.vx = 1; }
          if (m.x >= WIDTH - 2) { m.x = WIDTH - 2; m.vx = -1; }

          const hit = obs.get(`${m.x},${m.y}`);
          if (hit) {
            m.vx = Math.random() > 0.5 ? 1 : -1;
            m.x = Math.max(1, Math.min(WIDTH - 2, m.x + m.vx));
            if (hit === "O" && m.y > 4) m.y -= 3;
            else if (Math.random() > 0.65 && m.y > 2) m.y--;
          }
          if (m.y >= TRACK_HEIGHT - 1) { m.y = TRACK_HEIGHT - 1; winner = m; }
        }

        const camStart = Math.max(0, Math.min(TRACK_HEIGHT - VIEW_HEIGHT, leadY - Math.floor(VIEW_HEIGHT / 2)));
        const secs = Math.floor(step / FPS);
        const mm = String(Math.floor(secs / 60)).padStart(2, "0");
        const ss = String(secs % 60).padStart(2, "0");

        let frame = `${CLEAR}   🏁 10-MIN MARBLE RACE (${mm}:${ss}) 🏁\n`;
        for (let r = 0; r < VIEW_HEIGHT; r++) {
          const wy = camStart + r;
          let line = "|";
          for (let x = 1; x < WIDTH - 1; x++) {
            const m = marbles.find(mb => mb.x === x && mb.y === wy);
            if (m) line += `${m.col}●${RESET}`;
            else if (wy === TRACK_HEIGHT - 1) line += "=";
            else line += obs.get(`${x},${wy}`) || " ";
          }
          frame += line + "|\n";
        }

        if (winner || step >= 9000) {
          frame += winner ? `\n  🏆 Marble #${winner.id} WINS!\n${SHOW}` : `\n  ⏱️ Time's up!\n${SHOW}`;
          controller.enqueue(encoder.encode(frame));
          clearInterval(timer);
          controller.close();
        } else {
          frame += `\n  Depth: ${leadY}m / ${TRACK_HEIGHT}m (Ctrl+C to quit)\n`;
          controller.enqueue(encoder.encode(frame));
        }
      }, 1000 / FPS);
    },
    cancel() { clearInterval(timer); }
  });

  return new Response(stream, {
    headers: { "Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-cache" }
  });
}

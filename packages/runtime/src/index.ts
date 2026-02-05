// server.ts
type RequestMsg =
  | { id?: string | number; method: "ping" }
  | { id?: string | number; method: "echo"; params?: any }
  | { id?: string | number; method: "sum"; params?: { a: number; b: number } }
  | { id?: string | number; method: string; params?: any };

type ResponseMsg =
  | { id?: string | number; ok: true; result: any }
  | { id?: string | number; ok: false; error: { message: string; code?: string } };

function ok(id: ResponseMsg["id"], result: any): ResponseMsg {
  return { id, ok: true, result };
}
function err(id: ResponseMsg["id"], message: string, code?: string): ResponseMsg {
  return { id, ok: false, error: { message, code } };
}


function log(...args: any[]) {
  console.error("[runtime]", ...args)
}

async function writeLine(obj: unknown) {
  // Bun.write works with Bun.stdout (a BunFile). :contentReference[oaicite:2]{index=2}
  await Bun.write(Bun.stdout, JSON.stringify(obj) + "\n");
}

async function handle(msg: RequestMsg): Promise<ResponseMsg> {
  log(msg)
  const id = msg.id;

  switch (msg.method) {
    case "ping":
      return ok(id, "pong");

    case "echo":
      return ok(id, msg.params ?? null);

    case "sum": {
      const a = msg.params?.a;
      const b = msg.params?.b;
      if (typeof a !== "number" || typeof b !== "number") {
        return err(id, "sum expects params: { a: number, b: number }", "BAD_PARAMS");
      }
      return ok(id, a + b);
    }

    case 'setObjective':{
        return ok(id, "setObjective successfully received!")
    }

    default:
      return err(id, `unknown method: ${msg.method}`, "NO_METHOD");
  }
}

async function main() {
  const decoder = new TextDecoder();
  let buffer = "";

  // Bun.stdin.stream() yields Uint8Array chunks. :contentReference[oaicite:3]{index=3}
  for await (const chunk of Bun.stdin.stream()) {
    buffer += decoder.decode(chunk, { stream: true });

    while (true) {
      const nl = buffer.indexOf("\n");
      if (nl === -1) break;

      const line = buffer.slice(0, nl);
      buffer = buffer.slice(nl + 1);

      const trimmed = line.trim();
      if (!trimmed) continue;

      let req: RequestMsg;
      try {
        req = JSON.parse(trimmed);
      } catch {
        await writeLine(err(undefined, "invalid JSON", "BAD_JSON"));
        continue;
      }

      // Respond exactly once per request line.
      try {
        const res = await handle(req);
        await writeLine(res);
      } catch (e: any) {
        await writeLine(err(req?.id, e?.message ?? "internal error", "INTERNAL"));
      }
    }
  }

  // EOF: if there's trailing non-empty data without a newline, you can decide what to do.
  if (buffer.trim().length) {
    await writeLine(err(undefined, "trailing data without newline", "TRAILING_DATA"));
  }
}

main().catch(async (e) => {
  await writeLine(err(undefined, e?.message ?? "fatal", "FATAL"));
});

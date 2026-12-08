// =====================================================================
//  College Cup · Edge Function "generate-distractors"
//  Genera 3 opciones incorrectas (distractores) con Claude a partir de
//  la pregunta, la imagen (si hay) y la respuesta correcta.
//
//  Secretos necesarios (Supabase > Edge Functions > Secrets):
//    ANTHROPIC_API_KEY   -> tu llave de https://console.anthropic.com
//  Opcionales:
//    ANTHROPIC_MODEL     -> por defecto "claude-sonnet-5-5"
//    ANTHROPIC_VERSION   -> por defecto "2023-06-01"
// =====================================================================
import { createClient } from "jsr:@supabase/supabase-js@2";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const IMAGE_TYPES = ["image/jpeg", "image/png", "image/gif", "image/webp"];

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    // 1) Solo administradores
    const sb = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
    );
    const { data: isAdmin, error: adminErr } = await sb.rpc("is_admin");
    if (adminErr || !isAdmin) {
      return json({ error: "Solo los administradores pueden usar la IA." }, 403);
    }

    const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
    if (!apiKey) {
      return json({ error: "Falta configurar el secreto ANTHROPIC_API_KEY en Supabase." }, 500);
    }

    // 2) Datos de la pregunta
    const { statement, correct_answer, media_type, media_url, category, count: rawCount } =
      await req.json();
    // Cuántas opciones incorrectas generar (entre 1 y 5; por defecto 3)
    const count = Math.min(5, Math.max(1, Math.round(Number(rawCount) || 3)));
    if (!statement?.trim() || !correct_answer?.trim()) {
      return json({ error: "Escribe la pregunta y la respuesta correcta (opción A)." }, 400);
    }

    // 3) Imagen (si hay). Los videos no se pueden analizar.
    const content: Record<string, unknown>[] = [];
    let mediaNote = "";
    if (media_url && media_type === "image") {
      try {
        const r = await fetch(media_url);
        const type = (r.headers.get("content-type") ?? "").split(";")[0].trim();
        const buf = new Uint8Array(await r.arrayBuffer());
        if (r.ok && IMAGE_TYPES.includes(type) && buf.length <= 5 * 1024 * 1024) {
          content.push({
            type: "image",
            source: { type: "base64", media_type: type, data: encodeBase64(buf) },
          });
          mediaNote = "La pregunta incluye la imagen adjunta: úsala como contexto.";
        } else {
          mediaNote = "La pregunta tiene una imagen que no se pudo analizar; básate en el texto.";
        }
      } catch {
        mediaNote = "La pregunta tiene una imagen que no se pudo analizar; básate en el texto.";
      }
    } else if (media_url && media_type === "video") {
      mediaNote = "La pregunta incluye un video que no puedes ver; básate solo en el texto.";
    }

    content.push({
      type: "text",
      text: `Eres un experto creando evaluaciones teóricas de opción múltiple para College Cup, una academia deportiva.
Categoría de los alumnos: ${category || "no especificada"} (adapta el lenguaje y la dificultad a ese nivel).
${mediaNote}

Pregunta: """${statement}"""
Respuesta correcta: """${correct_answer}"""

Genera exactamente ${count} ${count === 1 ? "opción INCORRECTA" : "opciones INCORRECTAS"} (distractores) para esta pregunta. Reglas:
- Deben ser incorrectas para quien domina el tema, pero plausibles para quien no lo domina.
- Mismo idioma, estilo, formato y longitud aproximada que la respuesta correcta.
- No repitas ni parafrasees la respuesta correcta y no uses "todas las anteriores" ni "ninguna de las anteriores".
${count > 1 ? `- Las ${count} opciones deben ser distintas entre sí.` : ""}
Entrega el resultado OBLIGATORIAMENTE llamando a la herramienta guardar_opciones (sin texto adicional).
Si no puedes usar la herramienta, responde SOLO con un JSON así: {"distractors": [${Array(count).fill('"..."').join(", ")}]}`,
    });

    // 4) Llamada a Claude
    const res = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "x-api-key": apiKey,
        "anthropic-version": Deno.env.get("ANTHROPIC_VERSION") ?? "2023-06-01",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        model: Deno.env.get("ANTHROPIC_MODEL") ?? "claude-sonnet-5-5",
        max_tokens: 1024,
        tools: [{
          name: "guardar_opciones",
          description: `Guarda las ${count} opciones incorrectas generadas.`,
          input_schema: {
            type: "object",
            properties: {
              distractors: {
                type: "array",
                items: { type: "string" },
                minItems: count,
                maxItems: count,
              },
            },
            required: ["distractors"],
          },
        }],
        // Algunos modelos (ej. Sonnet 5.5) no aceptan forzar la herramienta,
        // así que se deja en "auto" y se pide usarla en las instrucciones.
        tool_choice: { type: "auto" },
        messages: [{ role: "user", content }],
      }),
    });

    if (!res.ok) {
      const detail = (await res.text()).slice(0, 300);
      return json({ error: `La IA respondió con error (${res.status}): ${detail}` }, 502);
    }

    const data = await res.json();
    const blocks: { type: string; input?: { distractors?: unknown }; text?: string }[] =
      data.content ?? [];
    let distractors: unknown = blocks.find((b) => b.type === "tool_use")?.input?.distractors;

    // Respaldo: si respondió con texto, buscar el JSON dentro del texto
    if (!Array.isArray(distractors)) {
      const text = blocks.filter((b) => b.type === "text").map((b) => b.text ?? "").join("\n");
      const match = text.match(/\{[\s\S]*\}/);
      if (match) {
        try {
          distractors = JSON.parse(match[0]).distractors;
        } catch {
          // se maneja abajo
        }
      }
    }
    if (
      !Array.isArray(distractors) ||
      distractors.length < count ||
      !distractors.every((d) => typeof d === "string" && d.trim())
    ) {
      return json({ error: "La IA no devolvió opciones válidas. Intenta de nuevo." }, 502);
    }

    return json({ distractors: distractors.slice(0, count).map((d) => String(d).trim()) });
  } catch (e) {
    return json({ error: `Error inesperado: ${(e as Error)?.message ?? e}` }, 500);
  }
});

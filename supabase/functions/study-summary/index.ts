// =====================================================================
//  College Cup · Edge Function "study-summary"
//  Genera con Claude:
//   - type "student": resumen personal de estudio de un resultado
//                     (incluye el progreso de las últimas 5 evaluaciones)
//   - type "group":   resumen grupal de una evaluación (para entrenadores)
//  Los resúmenes se guardan y se reutilizan (no se cobran dos veces).
//
//  Secretos (los mismos de generate-distractors):
//    ANTHROPIC_API_KEY   (obligatorio)
//    ANTHROPIC_MODEL     (opcional, por defecto "claude-sonnet-5-5")
//    ANTHROPIC_VERSION   (opcional, por defecto "2023-06-01")
// =====================================================================
import { createClient, SupabaseClient } from "jsr:@supabase/supabase-js@2";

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

class HttpError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

// deno-lint-ignore no-explicit-any
type Row = Record<string, any>;

// Lee todas las filas (PostgREST devuelve máximo 1000 por consulta)
async function fetchAll(
  build: (from: number, to: number) => PromiseLike<{ data: Row[] | null; error: unknown }>,
): Promise<Row[]> {
  const all: Row[] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await build(from, from + 999);
    if (error) throw new HttpError(500, `Error leyendo datos: ${JSON.stringify(error)}`);
    all.push(...(data ?? []));
    if (!data || data.length < 1000) break;
  }
  return all;
}

const pct = (n: number) => `${Math.round(n * 10) / 10}%`;

// ---------------------------------------------------------------- Claude
async function askClaude(
  prompt: string,
  toolName: string,
  schema: Row,
): Promise<Row> {
  const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
  if (!apiKey) {
    throw new HttpError(500, "Falta configurar el secreto ANTHROPIC_API_KEY en Supabase.");
  }

  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": apiKey,
      "anthropic-version": Deno.env.get("ANTHROPIC_VERSION") ?? "2023-06-01",
      "content-type": "application/json",
    },
    body: JSON.stringify({
      model: Deno.env.get("ANTHROPIC_MODEL") ?? "claude-sonnet-5-5",
      max_tokens: 1500,
      tools: [{
        name: toolName,
        description: "Guarda el resumen generado.",
        input_schema: schema,
      }],
      tool_choice: { type: "auto" },
      messages: [{
        role: "user",
        content: `${prompt}

Entrega el resultado OBLIGATORIAMENTE llamando a la herramienta ${toolName} (sin texto adicional).
Si no puedes usar la herramienta, responde SOLO con un objeto JSON con esos mismos campos.`,
      }],
    }),
  });

  if (!res.ok) {
    const detail = (await res.text()).slice(0, 300);
    throw new HttpError(502, `La IA respondió con error (${res.status}): ${detail}`);
  }

  const data = await res.json();
  const blocks: Row[] = data.content ?? [];
  const tool = blocks.find((b) => b.type === "tool_use");
  if (tool?.input && typeof tool.input === "object") return tool.input;

  // Respaldo: buscar el JSON dentro del texto
  const text = blocks.filter((b) => b.type === "text").map((b) => b.text ?? "").join("\n");
  const match = text.match(/\{[\s\S]*\}/);
  if (match) {
    try {
      return JSON.parse(match[0]);
    } catch {
      // se maneja abajo
    }
  }
  throw new HttpError(502, "La IA no devolvió un resumen válido. Intenta de nuevo.");
}

// ------------------------------------------------- Resumen del alumno
async function studentSummary(db: SupabaseClient, userId: string, isAdmin: boolean, resultId: string) {
  const { data: result } = await db.from("results").select("*").eq("id", resultId).maybeSingle();
  if (!result) throw new HttpError(404, "Resultado no encontrado.");
  if (result.student_id !== userId && !isAdmin) {
    throw new HttpError(403, "No tienes permiso para ver este resumen.");
  }

  // ¿Ya existe? -> se devuelve sin volver a cobrar
  const { data: saved } = await db.from("study_summaries")
    .select("summary, created_at").eq("result_id", resultId).maybeSingle();
  if (saved) return { summary: saved.summary, created_at: saved.created_at, cached: true };

  // Respuestas del alumno
  const answers = await fetchAll((a, b) =>
    db.from("result_answers").select("question_id, selected_option_id, is_correct, position")
      .eq("result_id", resultId).order("position").range(a, b)
  );
  if (answers.length === 0) {
    throw new HttpError(400, "Este resultado no tiene respuestas registradas.");
  }
  const qIds = answers.map((a) => a.question_id);
  const questions = await fetchAll((a, b) =>
    db.from("questions").select("id, statement, explanation").in("id", qIds).range(a, b)
  );
  const options = await fetchAll((a, b) =>
    db.from("question_options").select("id, question_id, content, is_correct")
      .in("question_id", qIds).range(a, b)
  );
  const qMap = new Map(questions.map((q) => [q.id, q]));
  const oMap = new Map(options.map((o) => [o.id, o]));

  const { data: quiz } = result.quiz_id
    ? await db.from("quizzes").select("title").eq("id", result.quiz_id).maybeSingle()
    : { data: null };

  const lines = answers.map((a, i) => {
    const q = qMap.get(a.question_id);
    const correct = options.find((o) => o.question_id === a.question_id && o.is_correct);
    const chosen = a.selected_option_id ? oMap.get(a.selected_option_id) : null;
    const status = a.is_correct ? "CORRECTA" : chosen ? "INCORRECTA" : "SIN RESPONDER";
    return `${i + 1}. [${status}] ${q?.statement ?? "(pregunta eliminada)"}
   Respuesta correcta: ${correct?.content ?? "—"}
   Respondió: ${chosen?.content ?? "(no respondió)"}${q?.explanation ? `\n   Explicación del entrenador: ${q.explanation}` : ""}`;
  });

  // Progreso: últimas 5 evaluaciones anteriores (formato compacto)
  const { data: prev } = await db.from("results")
    .select("id, percentage, created_at, quiz_id")
    .eq("student_id", result.student_id)
    .lt("created_at", result.created_at)
    .order("created_at", { ascending: false })
    .limit(5);
  let history = "No tiene evaluaciones anteriores.";
  if (prev && prev.length > 0) {
    const { data: prevSum } = await db.from("study_summaries")
      .select("result_id, focus_topics").in("result_id", prev.map((p) => p.id));
    const quizIds = prev.map((p) => p.quiz_id).filter(Boolean);
    const { data: prevQuizzes } = quizIds.length
      ? await db.from("quizzes").select("id, title").in("id", quizIds)
      : { data: [] as Row[] };
    history = prev.map((p) => {
      const topics = prevSum?.find((s) => s.result_id === p.id)?.focus_topics ?? [];
      const title = prevQuizzes?.find((q) => q.id === p.quiz_id)?.title ?? "Evaluación";
      const date = String(p.created_at).slice(0, 10);
      return `- ${date} "${title}": ${pct(Number(p.percentage))}${
        topics.length ? ` — temas que debía repasar: ${topics.join(", ")}` : ""
      }`;
    }).join("\n");
  }

  const firstName = String(result.student_name ?? "").trim().split(/\s+/)[0] || "alumno";

  const prompt =
    `Eres un entrenador amable de College Cup, una academia deportiva. Escribe un resumen de estudio PERSONAL para un alumno después de su evaluación teórica.

Alumno: ${firstName}
Categoría: ${result.category ?? "no especificada"} (adapta el lenguaje a la edad de esa categoría; si es una categoría infantil usa frases muy simples).
Evaluación: "${quiz?.title ?? "Evaluación"}" — ${result.score}/${result.total} puntos (${pct(Number(result.percentage))}).

Preguntas:
${lines.join("\n")}

Historial reciente (de la más reciente a la más antigua):
${history}

Reglas:
- Español, tono positivo y motivador, dirigido al alumno ("tú").
- Agrupa por TEMAS (ej. "Tiros libres", "Fuera de juego"), no repitas pregunta por pregunta.
- Basa los consejos en las respuestas correctas y explicaciones dadas; no inventes reglas.
- No lo compares con otros alumnos.
- Si sacó todo correcto, felicítalo y sugiere qué seguir practicando ("to_review" puede ir vacío).
- "progress": compara con el historial (mejoras o temas que se repiten). Si no hay historial, deja "progress" vacío ("").
- Breve: máximo 3 fortalezas y 3 temas para repasar; cada texto de 1 o 2 frases.
- "focus_topics": nombres cortos de los temas a repasar (se usarán para medir su progreso).`;

  const summary = await askClaude(prompt, "guardar_resumen", {
    type: "object",
    properties: {
      greeting: { type: "string", description: "Saludo y frase sobre su resultado" },
      strengths: { type: "array", items: { type: "string" } },
      to_review: {
        type: "array",
        items: {
          type: "object",
          properties: { topic: { type: "string" }, tip: { type: "string" } },
          required: ["topic", "tip"],
        },
      },
      progress: { type: "string", description: "Comparación con el historial; vacío si no hay" },
      advice: { type: "string", description: "Consejo para la próxima evaluación" },
      focus_topics: { type: "array", items: { type: "string" } },
    },
    required: ["greeting", "strengths", "to_review", "advice", "focus_topics"],
  });

  const focus = Array.isArray(summary.focus_topics)
    ? summary.focus_topics.map(String).slice(0, 5)
    : [];

  const { data: inserted, error } = await db.from("study_summaries").upsert({
    result_id: resultId,
    student_id: result.student_id,
    summary,
    focus_topics: focus,
    percentage: result.percentage,
  }).select("created_at").single();
  if (error) throw new HttpError(500, `No se pudo guardar el resumen: ${error.message}`);

  return { summary, created_at: inserted.created_at, cached: false };
}

// ------------------------------------------------- Resumen grupal
async function groupSummary(db: SupabaseClient, quizId: string) {
  const { data: quiz } = await db.from("quizzes")
    .select("id, title, category_id, closes_at").eq("id", quizId).maybeSingle();
  if (!quiz) throw new HttpError(404, "Evaluación no encontrada.");

  const results = await fetchAll((a, b) =>
    db.from("results").select("id, percentage").eq("quiz_id", quizId).range(a, b)
  );
  if (results.length === 0) {
    throw new HttpError(400, "Todavía ningún alumno ha realizado esta evaluación.");
  }

  // ¿Ya existe con la misma cantidad de resultados? -> se reutiliza
  const { data: saved } = await db.from("quiz_group_summaries")
    .select("summary, results_count, created_at").eq("quiz_id", quizId).maybeSingle();
  if (saved && saved.results_count === results.length) {
    return { ...saved, cached: true };
  }

  const { data: cat } = await db.from("categories")
    .select("name").eq("id", quiz.category_id).maybeSingle();
  const { count: totalStudents } = await db.from("profiles")
    .select("id", { count: "exact", head: true })
    .eq("category_id", quiz.category_id)
    .not("role", "in", "(admin,coach)");

  const resultIds = results.map((r) => r.id);
  const answers: Row[] = [];
  for (let i = 0; i < resultIds.length; i += 200) {
    const chunk = resultIds.slice(i, i + 200);
    answers.push(...await fetchAll((a, b) =>
      db.from("result_answers").select("question_id, selected_option_id, is_correct")
        .in("result_id", chunk).range(a, b)
    ));
  }

  const qq = await fetchAll((a, b) =>
    db.from("quiz_questions").select("question_id, position").eq("quiz_id", quizId)
      .order("position").range(a, b)
  );
  const qIds = [...new Set([...qq.map((x) => x.question_id), ...answers.map((x) => x.question_id)])];
  const questions = await fetchAll((a, b) =>
    db.from("questions").select("id, statement").in("id", qIds).range(a, b)
  );
  const options = await fetchAll((a, b) =>
    db.from("question_options").select("id, question_id, content, is_correct")
      .in("question_id", qIds).range(a, b)
  );

  const avg = results.reduce((s, r) => s + Number(r.percentage), 0) / results.length;
  const passed = results.filter((r) => Number(r.percentage) >= 60).length;

  const lines = qIds.map((qid, i) => {
    const q = questions.find((x) => x.id === qid);
    const rows = answers.filter((a) => a.question_id === qid);
    const ok = rows.filter((a) => a.is_correct).length;
    const correct = options.find((o) => o.question_id === qid && o.is_correct);
    const wrongCounts = new Map<string, number>();
    for (const a of rows) {
      if (!a.is_correct && a.selected_option_id) {
        wrongCounts.set(a.selected_option_id, (wrongCounts.get(a.selected_option_id) ?? 0) + 1);
      }
    }
    const top = [...wrongCounts.entries()].sort((x, y) => y[1] - x[1])[0];
    const topText = top
      ? `\n   Error más común (${top[1]} alumnos): ${options.find((o) => o.id === top[0])?.content ?? "—"}`
      : "";
    return `${i + 1}. ${q?.statement ?? "(pregunta eliminada)"}
   Aciertos: ${ok} de ${rows.length} (${rows.length ? pct((ok * 100) / rows.length) : "—"})
   Respuesta correcta: ${correct?.content ?? "—"}${topText}`;
  });

  const prompt =
    `Eres un asistente para los entrenadores de College Cup, una academia deportiva. Analiza los resultados de una evaluación teórica de un grupo y escribe un resumen para los ENTRENADORES.

Evaluación: "${quiz.title}"
Categoría: ${cat?.name ?? "—"}
Alumnos que la realizaron: ${results.length}${totalStudents != null ? ` de ${totalStudents} de la categoría` : ""}
Promedio: ${pct(avg)} · Aprobados (≥60%): ${passed} de ${results.length}

Resultados por pregunta:
${lines.join("\n")}

Reglas:
- Español, tono profesional y práctico, dirigido a entrenadores.
- Agrupa por TEMAS, no pregunta por pregunta.
- "weak_topics": máximo 4, ordenados del más al menos preocupante, con el dato que lo respalda (ej. "solo 4 de 12 acertaron").
- "training_ideas": 2 a 4 ideas concretas para repasar esos temas en el próximo entrenamiento.
- No menciones nombres de alumnos. No inventes reglas.`;

  const summary = await askClaude(prompt, "guardar_resumen_grupal", {
    type: "object",
    properties: {
      overview: { type: "string", description: "2 o 3 frases con la visión general del grupo" },
      strengths: { type: "array", items: { type: "string" } },
      weak_topics: {
        type: "array",
        items: {
          type: "object",
          properties: {
            topic: { type: "string" },
            detail: { type: "string" },
            suggestion: { type: "string" },
          },
          required: ["topic", "detail", "suggestion"],
        },
      },
      training_ideas: { type: "array", items: { type: "string" } },
    },
    required: ["overview", "strengths", "weak_topics", "training_ideas"],
  });

  const row = { quiz_id: quizId, summary, results_count: results.length, created_at: new Date().toISOString() };
  const { error } = await db.from("quiz_group_summaries").upsert(row);
  if (error) throw new HttpError(500, `No se pudo guardar el resumen: ${error.message}`);

  return { summary, results_count: results.length, created_at: row.created_at, cached: false };
}

// ---------------------------------------------------------------- main
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!serviceKey) throw new HttpError(500, "Falta SUPABASE_SERVICE_ROLE_KEY en la función.");

    // Usuario que llama
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.replace(/^Bearer\s+/i, "");
    const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user } } = await userClient.auth.getUser(token);
    if (!user) throw new HttpError(401, "Inicia sesión de nuevo.");
    const { data: isAdmin } = await userClient.rpc("is_admin");

    // Cliente con permisos de servicio (solo dentro de esta función)
    const db = createClient(url, serviceKey);

    const body = await req.json();
    if (body.type === "student" && body.result_id) {
      return json(await studentSummary(db, user.id, isAdmin === true, body.result_id));
    }
    if (body.type === "group" && body.quiz_id) {
      if (isAdmin !== true) {
        throw new HttpError(403, "Solo los administradores pueden ver el resumen grupal.");
      }
      return json(await groupSummary(db, body.quiz_id));
    }
    throw new HttpError(400, "Solicitud inválida.");
  } catch (e) {
    const status = e instanceof HttpError ? e.status : 500;
    return json({ error: (e as Error)?.message ?? String(e) }, status);
  }
});

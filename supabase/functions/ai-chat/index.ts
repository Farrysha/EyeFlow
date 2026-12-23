// Holds the AI key and forwards chat requests from signed-in users.
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const reply = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: cors });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  // The public app key alone is not enough: require a logged-in user.
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
  );
  const token = req.headers.get("Authorization")?.replace("Bearer ", "") ?? "";
  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data.user) return reply({ error: "Not signed in" }, 401);

  const key = Deno.env.get("LLM_API_KEY");
  const url = Deno.env.get("LLM_URL");
  const model = Deno.env.get("LLM_MODEL");
  if (!key || !url || !model) return reply({ error: "Secrets are not set" }, 500);

  const raw = await req.text();
  if (raw.length > 200_000) return reply({ error: "Request too large" }, 413);
  const { messages, tools } = JSON.parse(raw);

  const res = await fetch(url, {
    method: "POST",
    headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify({ model, messages, tools }),
  });
  const body = await res.text();
  if (!res.ok) console.error(res.status, body);
  if (!res.ok) return reply({ error: "AI provider error" }, res.status);
  return new Response(body, { headers: { ...cors, "Content-Type": "application/json" } });
});

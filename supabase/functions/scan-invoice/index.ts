import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const allowedMimeTypes = new Set([
  "image/jpeg",
  "image/jpg",
  "image/png",
  "image/webp",
  "image/heic",
  "image/heif",
]);

const maxImageBytes = 8 * 1024 * 1024;

const invoiceSchema = {
  type: "OBJECT",
  properties: {
    supplierName: { type: "STRING", nullable: true },
    invoiceNumber: { type: "STRING", nullable: true },
    invoiceDate: { type: "STRING", nullable: true },
    items: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          name: { type: "STRING", nullable: true },
          quantity: { type: "NUMBER", nullable: true },
          unit: { type: "STRING", nullable: true },
          unitPrice: { type: "NUMBER", nullable: true },
          totalPrice: { type: "NUMBER", nullable: true },
        },
      },
    },
    subtotal: { type: "NUMBER", nullable: true },
    tax: { type: "NUMBER", nullable: true },
    grandTotal: { type: "NUMBER", nullable: true },
  },
  required: [
    "supplierName",
    "invoiceNumber",
    "invoiceDate",
    "items",
    "subtotal",
    "tax",
    "grandTotal",
  ],
};

type InvoiceItem = {
  name: string | null;
  quantity: number | null;
  unit: string | null;
  unitPrice: number | null;
  totalPrice: number | null;
};

type InvoiceResult = {
  supplierName: string | null;
  invoiceNumber: string | null;
  invoiceDate: string | null;
  items: InvoiceItem[];
  subtotal: number | null;
  tax: number | null;
  grandTotal: number | null;
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return json({ error: "Use POST to scan an invoice image." }, 405);
  }

  try {
    const user = await requireUser(req);
    if (user instanceof Response) return user;

    const geminiKey = Deno.env.get("GEMINI_API_KEY");
    if (!geminiKey) {
      return json({ error: "Invoice scanning is not configured." }, 500);
    }

    const image = await readImage(req);
    if (image instanceof Response) return image;

    const extracted = await extractInvoice(geminiKey, image.mimeType, image.base64);
    if (extracted instanceof Response) return extracted;

    return json(extracted, 200);
  } catch (error) {
    console.error("scan-invoice failed", error);
    return json({ error: "Unable to scan the invoice. Please try again." }, 500);
  }
});

async function requireUser(req: Request): Promise<{ id: string } | Response> {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return json({ error: "Sign in before scanning an invoice." }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const publishableKey = readPublishableKey();
  if (!supabaseUrl || !publishableKey) {
    return json({ error: "Invoice scanning is not configured." }, 500);
  }

  const token = authHeader.slice("Bearer ".length).trim();
  const supabase = createClient(supabaseUrl, publishableKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data.user) {
    return json({ error: "Sign in before scanning an invoice." }, 401);
  }

  return { id: data.user.id };
}

function readPublishableKey(): string {
  const direct = Deno.env.get("SUPABASE_ANON_KEY") ??
    Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  if (direct) return direct;

  const named = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (!named) return "";
  try {
    const parsed = JSON.parse(named) as Record<string, string>;
    return parsed.default ?? Object.values(parsed)[0] ?? "";
  } catch {
    return "";
  }
}

async function readImage(
  req: Request,
): Promise<{ mimeType: string; base64: string } | Response> {
  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Send the invoice image as JSON." }, 400);
  }

  if (!body || typeof body !== "object") {
    return json({ error: "Send the invoice image as JSON." }, 400);
  }

  const payload = body as Record<string, unknown>;
  const mimeType = typeof payload.mimeType === "string"
    ? payload.mimeType.trim().toLowerCase()
    : "";
  let base64 = typeof payload.imageBase64 === "string"
    ? payload.imageBase64.trim()
    : "";

  const dataUrl = base64.match(/^data:(image\/[a-zA-Z0-9.+-]+);base64,(.+)$/);
  if (dataUrl) {
    base64 = dataUrl[2];
  }

  if (!allowedMimeTypes.has(mimeType)) {
    return json({
      error: "Upload a JPEG, PNG, WEBP, or HEIC invoice image.",
    }, 400);
  }
  if (!base64) {
    return json({ error: "The invoice image is missing." }, 400);
  }

  let bytes: Uint8Array;
  try {
    bytes = Uint8Array.from(atob(base64), (char) => char.charCodeAt(0));
  } catch {
    return json({ error: "The invoice image could not be read." }, 400);
  }

  if (bytes.byteLength === 0) {
    return json({ error: "The invoice image is empty." }, 400);
  }
  if (bytes.byteLength > maxImageBytes) {
    return json({ error: "The invoice image must be 8 MB or smaller." }, 400);
  }

  return { mimeType: mimeType === "image/jpg" ? "image/jpeg" : mimeType, base64 };
}

async function extractInvoice(
  geminiKey: string,
  mimeType: string,
  base64: string,
): Promise<InvoiceResult | Response> {
  const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.5-flash-lite";
  const requestBody = JSON.stringify({
    contents: [
      {
        parts: [
          {
            text:
              "Read this supplier invoice image. Extract only information that is visible. " +
              "If a field is missing, unreadable, or uncertain, return null. " +
              "Do not guess, invent, or calculate a value that is not printed. " +
              "Extract only supplierName, invoiceNumber, invoiceDate, line items, subtotal, tax, and grandTotal. " +
              "Do not extract payment details, addresses, due dates, or stock settings. " +
              "Use YYYY-MM-DD for invoiceDate when the date is readable. " +
              "Keep units as printed, such as bag, tin, sack, pack, Litres, or kg. " +
              "Return unit prices as numbers even if the invoice shows RM 68.00. " +
              "Use the seller name as supplierName, not the Bill To customer. " +
              "Skip blank table rows. Return one items entry for each invoice line.",
          },
          { inlineData: { mimeType, data: base64 } },
        ],
      },
    ],
    generationConfig: {
      responseMimeType: "application/json",
      responseSchema: invoiceSchema,
    },
  });

  let lastStatus = 0;
  for (let attempt = 1; attempt <= 3; attempt++) {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 25000);
    try {
      const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": geminiKey,
          },
          body: requestBody,
          signal: controller.signal,
        },
      );
      lastStatus = response.status;

      if (response.ok) {
        const payload = await response.json();
        const text = payload?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (typeof text !== "string" || text.trim() === "") {
          return json({
            error: "No invoice details could be read from this image.",
          }, 422);
        }
        try {
          return normalizeInvoice(JSON.parse(text));
        } catch {
          return json({
            error:
              "The invoice details were incomplete. Try another image or enter it manually.",
          }, 422);
        }
      }

      const retryable = response.status === 429 || response.status >= 500;
      console.error("Gemini request failed", response.status, "attempt", attempt);
      if (!retryable || attempt === 3) break;
      await delay(400 * attempt);
    } catch (error) {
      lastStatus = 503;
      console.error("Gemini request error", error, "attempt", attempt);
      if (attempt === 3) break;
      await delay(400 * attempt);
    } finally {
      clearTimeout(timeout);
    }
  }

  if (lastStatus === 429 || lastStatus >= 500) {
    return json({
      error:
        "The invoice scanner is temporarily unavailable. Wait a moment and tap Retry.",
    }, 503);
  }

  return json({
    error: "The invoice could not be read. Try another image or enter it manually.",
  }, 502);
}

function delay(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function normalizeInvoice(value: unknown): InvoiceResult {
  const source = value && typeof value === "object"
    ? value as Record<string, unknown>
    : {};
  const rawItems = Array.isArray(source.items) ? source.items : [];

  return {
    supplierName: asText(source.supplierName),
    invoiceNumber: asText(source.invoiceNumber),
    invoiceDate: asText(source.invoiceDate),
    items: rawItems.map((item) => {
      const row = item && typeof item === "object"
        ? item as Record<string, unknown>
        : {};
      return {
        name: asText(row.name),
        quantity: asNumber(row.quantity),
        unit: asText(row.unit),
        unitPrice: asNumber(row.unitPrice),
        totalPrice: asNumber(row.totalPrice),
      };
    }),
    subtotal: asNumber(source.subtotal),
    tax: asNumber(source.tax),
    grandTotal: asNumber(source.grandTotal),
  };
}

function asText(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const text = value.trim();
  return text === "" ? null : text;
}

function asNumber(value: unknown): number | null {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string" && value.trim() !== "") {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return parsed;
    const match = value.replaceAll(",", "").match(/-?\d+(?:\.\d+)?/);
    if (!match) return null;
    const extracted = Number(match[0]);
    return Number.isFinite(extracted) ? extracted : null;
  }
  return null;
}

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

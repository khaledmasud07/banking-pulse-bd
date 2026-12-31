import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const RECIPIENT_EMAIL = "khaled.masud.bb@gmail.com";
const RESEND_ENDPOINT = "https://api.resend.com/emails";

interface FeedbackRecord {
  id?: string;
  category?: string;
  message?: string;
  contact_optional?: string | null;
  app_version?: string | null;
  created_at?: string;
}

interface WebhookPayload {
  type?: string;
  table?: string;
  record?: FeedbackRecord;
  dry_run?: boolean;
}

function escapeHtml(raw: string): string {
  return raw
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function formatDhakaTime(isoTimestamp?: string): string {
  const date = isoTimestamp ? new Date(isoTimestamp) : new Date();
  if (Number.isNaN(date.getTime())) {
    return new Date().toISOString();
  }
  return new Intl.DateTimeFormat("en-GB", {
    timeZone: "Asia/Dhaka",
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hour12: true,
  }).format(date) + " BST";
}

function buildHtmlBody(record: FeedbackRecord): string {
  const category = escapeHtml((record.category ?? "General").trim() || "General");
  const message = escapeHtml((record.message ?? "").trim()).replace(/\n/g, "<br/>");
  const contact = escapeHtml((record.contact_optional ?? "").trim() || "Not provided");
  const version = escapeHtml((record.app_version ?? "").trim() || "Unknown");
  const dhakaTime = escapeHtml(formatDhakaTime(record.created_at));

  return `
<!DOCTYPE html>
<html>
  <body style="margin:0;padding:24px;background:#F2F2F7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;color:#111827;">
    <div style="max-width:560px;margin:0 auto;background:#FFFFFF;border-radius:20px;border:1px solid #E5E7EB;overflow:hidden;">
      <div style="background:linear-gradient(135deg,#064E3B,#0A2540);padding:20px 24px;color:#FFFFFF;">
        <div style="font-size:11px;font-weight:700;letter-spacing:1.2px;opacity:0.85;text-transform:uppercase;">Banking Pulse BD</div>
        <h2 style="margin:6px 0 0;font-size:19px;font-weight:700;">New User Feedback Alert</h2>
      </div>
      <div style="padding:22px 24px;">
        <div style="margin-bottom:16px;">
          <span style="display:inline-block;padding:4px 10px;border-radius:999px;background:#ECFDF5;color:#047857;font-size:12px;font-weight:700;border:1px solid #A7F3D0;">
            ${category}
          </span>
        </div>

        <div style="padding:14px 16px;background:#F9FAFB;border-radius:14px;border:1px solid #E5E7EB;margin-bottom:18px;">
          <div style="font-size:11px;font-weight:700;color:#6B7280;text-transform:uppercase;letter-spacing:0.6px;margin-bottom:6px;">Message</div>
          <div style="font-size:15px;line-height:1.55;color:#111827;">${message}</div>
        </div>

        <table style="width:100%;border-collapse:collapse;font-size:13px;">
          <tr>
            <td style="padding:7px 0;color:#6B7280;font-weight:600;width:140px;">User Contact</td>
            <td style="padding:7px 0;color:#111827;font-weight:600;">${contact}</td>
          </tr>
          <tr>
            <td style="padding:7px 0;color:#6B7280;font-weight:600;border-top:1px solid #F3F4F6;">App Version</td>
            <td style="padding:7px 0;color:#111827;border-top:1px solid #F3F4F6;">${version}</td>
          </tr>
          <tr>
            <td style="padding:7px 0;color:#6B7280;font-weight:600;border-top:1px solid #F3F4F6;">Submitted (BD Time)</td>
            <td style="padding:7px 0;color:#111827;border-top:1px solid #F3F4F6;">${dhakaTime}</td>
          </tr>
        </table>
      </div>
      <div style="padding:12px 24px;background:#F9FAFB;border-top:1px solid #E5E7EB;font-size:11px;color:#6B7280;">
        Delivered securely via Supabase Database Webhook · Zero client read access
      </div>
    </div>
  </body>
</html>`.trim();
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { status: 200 });
  }

  try {
    const payload = (await req.json()) as WebhookPayload;
    const resendKey = Deno.env.get("RESEND_API_KEY")?.trim() ?? "";

    if (payload.dry_run === true) {
      return new Response(
        JSON.stringify({ ok: true, resend_configured: resendKey.length > 0 }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    }

    const record: FeedbackRecord = payload.record ?? (payload as unknown as FeedbackRecord);
    const cleanMessage = (record.message ?? "").trim();
    if (!cleanMessage) {
      return new Response(
        JSON.stringify({ error: "Feedback message is required." }),
        { status: 400, headers: { "Content-Type": "application/json" } },
      );
    }

    if (!resendKey) {
      console.error("RESEND_API_KEY secret is not configured.");
      return new Response(
        JSON.stringify({ error: "RESEND_API_KEY secret missing." }),
        { status: 500, headers: { "Content-Type": "application/json" } },
      );
    }

    const category = (record.category ?? "General").trim() || "General";
    const fromEmail =
      Deno.env.get("RESEND_FROM_EMAIL")?.trim() ||
      "BB Pulse Feedback <onboarding@resend.dev>";

    const resendResp = await fetch(RESEND_ENDPOINT, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${resendKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        from: fromEmail,
        to: [RECIPIENT_EMAIL],
        subject: `[Banking Pulse Feedback] ${category}`,
        html: buildHtmlBody(record),
        ...(record.contact_optional && record.contact_optional.includes("@")
          ? { reply_to: record.contact_optional.trim() }
          : {}),
      }),
    });

    const respBody = await resendResp.text();
    if (!resendResp.ok) {
      console.error("Resend API error:", resendResp.status, respBody);
      return new Response(
        JSON.stringify({ error: "Email delivery failed", status: resendResp.status }),
        { status: 502, headers: { "Content-Type": "application/json" } },
      );
    }

    return new Response(
      JSON.stringify({ ok: true, delivered_to: RECIPIENT_EMAIL }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  } catch (err) {
    console.error("send-feedback-email error:", err);
    return new Response(
      JSON.stringify({ error: "Unexpected error processing feedback webhook." }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }
});

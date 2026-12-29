// Order emails through Resend. Drop in as src/services/mailer.js
//   bun add resend
// Env: RESEND_API_KEY, MAIL_FROM (e.g. "TBL Logistics <notifications@tbl.ng>"; the
//      domain must be verified in Resend), APP_URL (optional, default https://app.tbl.ng)
import { Resend } from "resend";

const resend = process.env.RESEND_API_KEY
  ? new Resend(process.env.RESEND_API_KEY)
  : null;
const FROM = process.env.MAIL_FROM || "TBL Logistics <notifications@tbl.ng>";
const APP_URL = process.env.APP_URL || "https://app.tbl.ng";
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

// Everything that ends up in the email comes from user input: escape it.
const esc = (v) =>
  String(v ?? "").replace(/[&<>"']/g, (c) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  }[c]));

// JSON columns may come back as strings or as real arrays depending on how they were stored.
const parse = (v, fallback = []) => {
  if (v == null) return fallback;
  if (typeof v === "string") {
    try { return JSON.parse(v); } catch { return fallback; }
  }
  return v;
};

// Same rule as the app's Delivery.isDelivered.
export const isCompleted = (d) => {
  const stops = parse(d.stops);
  const dates = parse(d.stopsdate);
  const empty = (x) => x == null || x === "" || x === "null";
  return (
    !d.iscanceled &&
    stops.length > 0 &&
    dates.length === stops.length &&
    !dates.some(empty)
  );
};

function stopsHtml(d) {
  const stops = parse(d.stops);
  const items = parse(d.stopitems);
  const dates = parse(d.stopsdate);
  const rows = stops.map((name, i) => {
    const lines = (items[i] || [])
      .map((it) => `${esc(it.type)}${it.invoiceNo ? ` (Invoice ${esc(it.invoiceNo)})` : ""}`)
      .join("<br>");
    const when = dates[i] ? `<br><small>Delivered ${esc(dates[i])}</small>` : "";
    return `<tr><td style="padding:8px;border-bottom:1px solid #eee"><b>${esc(name)}</b>${when}</td>
            <td style="padding:8px;border-bottom:1px solid #eee">${lines || "&mdash;"}</td></tr>`;
  });
  return `<table style="border-collapse:collapse;width:100%;font-size:14px">
    <tr><th align="left" style="padding:8px">Facility</th><th align="left" style="padding:8px">Commodities</th></tr>
    ${rows.join("")}</table>`;
}

const wrap = (title, intro, d) => `
<div style="font-family:Arial,sans-serif;max-width:560px;margin:auto;color:#222">
  <h2 style="color:#d9251d;margin-bottom:4px">${esc(title)}</h2>
  <p>${intro}</p>
  <p><b>Waybill:</b> ${esc(d.waybill)}<br>
     <b>Vehicle:</b> ${esc(d.truckno || "N/A")}</p>
  ${stopsHtml(d)}
  <p style="color:#888;font-size:12px;margin-top:24px">TBL Logistics &middot; ${esc(APP_URL)}</p>
</div>`;

async function send(to, subject, html) {
  if (!resend) { console.warn("[mailer] RESEND_API_KEY not set, email skipped"); return false; }
  const { error } = await resend.emails.send({ from: FROM, to, subject, html });
  if (error) { console.error("[mailer] Resend rejected the email:", error); return false; }
  return true;
}

// Pass in your drizzle handles so this file doesn't depend on your folder layout:
//   createNotifier({ db, deliveries, eq })
export function createNotifier({ db, deliveries, eq }) {
  const mark = (id, col) =>
    db.update(deliveries).set({ [col]: new Date().toISOString().slice(0, 19).replace("T", " ") })
      .where(eq(deliveries.id, id));

  return {
    // Call after a delivery is created. `d` = the full saved row (needs id).
    async notifyCreated(d) {
      if (d.notifiedcreatedat || !EMAIL_RE.test(d.receiveremail || "")) return;
      const ok = await send(
        d.receiveremail,
        `Order ${d.waybill} has been created`,
        wrap("Your order has been created",
             "A delivery has been booked for you. We will email you again once it is complete.", d),
      );
      if (ok) await mark(d.id, "notifiedcreatedat");
    },

    // Call after any update to stopsdate. Sends once, when every stop is delivered.
    async notifyCompleted(d) {
      if (d.notifiedcompletedat || !isCompleted(d) || !EMAIL_RE.test(d.receiveremail || "")) return;
      const ok = await send(
        d.receiveremail,
        `Order ${d.waybill} has been delivered`,
        wrap("Your order has been delivered",
             "All stops on this delivery have been completed.", d),
      );
      if (ok) await mark(d.id, "notifiedcompletedat");
    },
  };
}

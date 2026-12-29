// Commodity types are stored one per row in `appinfos`: title = "commodity_type", stringValue = the name.
// ONLY needed if /utils/appinfo is not already exposed by the generic CRUD helper that serves
// /utils/location (same list shape: { data: { data: [...] } }, same page/pageSize=0 convention).
// `requireAuth` / `requireAdmin` stand for your existing middleware: use their real names.
import { and, eq } from "drizzle-orm";
import { appinfos } from "../../drizzle/schema.js"; // adjust path

export function mountAppInfo(utils, db, { requireAuth, requireAdmin }) {
  // Every signed-in role needs the list (drivers use it on the VAR form).
  utils.get("/appinfo", requireAuth, async (c) => {
    const rows = await db.select().from(appinfos);
    return c.json({ data: { data: rows } });
  });

  utils.post("/appinfo", requireAdmin, async (c) => {
    const { title, stringValue } = await c.req.json();
    const name = String(stringValue ?? "").trim();
    if (title !== "commodity_type" || !name || name.length > 120) {
      return c.json({ error: "Invalid commodity type" }, 400);
    }
    const existing = await db.select().from(appinfos).where(eq(appinfos.title, title));
    if (existing.some((r) => (r.stringValue || "").toLowerCase() === name.toLowerCase())) {
      return c.json({ error: `"${name}" already exists` }, 409);
    }
    await db.insert(appinfos).values({ title, stringValue: name });
    return c.json({ data: true }, 201);
  });

  utils.delete("/appinfo/:id", requireAdmin, async (c) => {
    // Only commodity rows: never let this endpoint delete other config.
    await db.delete(appinfos).where(
      and(eq(appinfos.id, Number(c.req.param("id"))), eq(appinfos.title, "commodity_type")),
    );
    return c.json({ data: true });
  });
}

/**
 * Demo seed: two UCL 2025-26 fixtures.
 *
 *  1) Arsenal vs PSG  — Final  (NS / upcoming)  — Sat 30 May 2026 12:00 EDT
 *  2) Bayern vs PSG   — Semis  (FT / finished, with mock events for live-feed
 *                                demo) — Wed 06 May 2026 21:00 CEST
 *
 * Free-tier API-Football blocks the 2025 season so we hardcode these.
 *
 * Run: node firebase/scripts/seed-ucl-final.js
 */

const path = require("path");
const admin = require(path.resolve(__dirname, "../functions/node_modules/firebase-admin"));
const serviceAccount = require(path.resolve(__dirname, "../serviceAccountKey.json"));

admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();

// ───────────────────────────────────────────────────────────────────────────
// 1) FINAL — Arsenal vs PSG — Sat 30 May 2026 12:00 EDT (= 16:00 UTC)
// ───────────────────────────────────────────────────────────────────────────
const finalKickoff = new Date("2026-05-30T16:00:00Z");
const FINAL_ID = 9999001;

const finalMatch = {
  id: FINAL_ID,
  fixtureId: FINAL_ID,
  timestamp: Math.floor(finalKickoff.getTime() / 1000),
  date: finalKickoff.toISOString(),

  status: "NS",
  statusLong: "Not Started",
  elapsed: null,

  homeTeamId: 42,
  homeTeamName: "Arsenal",
  homeTeamLogo: "https://media.api-sports.io/football/teams/42.png",
  awayTeamId: 85,
  awayTeamName: "Paris Saint Germain",
  awayTeamLogo: "https://media.api-sports.io/football/teams/85.png",

  homeGoals: null,
  awayGoals: null,

  leagueId: 2,
  leagueName: "UEFA Champions League",
  season: 2025,
  round: "Final",

  venueName: "Puskás Aréna",
  venueCity: "Budapest",

  lastUpdated: Date.now(),
};

// ───────────────────────────────────────────────────────────────────────────
// 2) SEMIFINAL — Bayern Munich vs PSG — Wed 06 May 2026 21:00 CEST (= 19:00 UTC)
//    1-1 on the night: Dembélé 2', Kane 90+3'.
// ───────────────────────────────────────────────────────────────────────────
const semiKickoff = new Date("2026-05-06T19:00:00Z");
const SEMI_ID = 9999002;

const BAYERN = { id: 157, name: "Bayern Munich" };
const PSG = { id: 85, name: "Paris Saint Germain" };

const semiEvents = [
  { time: 2,  teamId: PSG.id,    teamName: PSG.name,    player: "Ousmane Dembélé", type: "Goal", detail: "Normal Goal" },
  { time: 93, teamId: BAYERN.id, teamName: BAYERN.name, player: "Harry Kane",       type: "Goal", detail: "Normal Goal" },
];

const semiMatch = {
  id: SEMI_ID,
  fixtureId: SEMI_ID,
  timestamp: Math.floor(semiKickoff.getTime() / 1000),
  date: semiKickoff.toISOString(),

  status: "FT",
  statusLong: "Match Finished",
  elapsed: 90,

  homeTeamId: BAYERN.id,
  homeTeamName: BAYERN.name,
  homeTeamLogo: `https://media.api-sports.io/football/teams/${BAYERN.id}.png`,
  awayTeamId: PSG.id,
  awayTeamName: PSG.name,
  awayTeamLogo: `https://media.api-sports.io/football/teams/${PSG.id}.png`,

  homeGoals: 1,
  awayGoals: 1,

  leagueId: 2,
  leagueName: "UEFA Champions League",
  season: 2025,
  round: "Semi-finals",

  venueName: "Allianz Arena",
  venueCity: "Munich",

  events: semiEvents,

  lastUpdated: Date.now(),
};

// ───────────────────────────────────────────────────────────────────────────

async function main() {
  await db.collection("matches").doc(String(FINAL_ID)).set(finalMatch, { merge: true });
  console.log(`✅ Seeded FINAL  → matches/${FINAL_ID}`);
  console.log(`   Arsenal vs PSG  ·  ${finalMatch.date}  ·  ${finalMatch.venueName}`);

  await db.collection("matches").doc(String(SEMI_ID)).set(semiMatch, { merge: true });
  console.log(`✅ Seeded SEMI   → matches/${SEMI_ID}`);
  console.log(`   Bayern ${semiMatch.homeGoals}-${semiMatch.awayGoals} PSG  ·  ${semiMatch.date}  ·  ${semiEvents.length} events`);

  process.exit(0);
}

main().catch((err) => {
  console.error("❌ Seed failed:", err);
  process.exit(1);
});

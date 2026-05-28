/**
 * League configuration and constants for multi-competition tracking
 */

export interface LeagueConfig {
  id: number;
  name: string;
  country: string;
  season: number;
}

/**
 * Leagues tracked by the Banter app
 * All 6 supported leagues plus Champions League
 */
export const TRACKED_LEAGUES: LeagueConfig[] = [
  {
    id: 39,
    name: "Premier League",
    country: "England",
    season: 2025,
  },
  {
    id: 140,
    name: "La Liga",
    country: "Spain",
    season: 2025,
  },
  {
    id: 135,
    name: "Serie A",
    country: "Italy",
    season: 2025,
  },
  {
    id: 78,
    name: "Bundesliga",
    country: "Germany",
    season: 2025,
  },
  {
    id: 61,
    name: "Ligue 1",
    country: "France",
    season: 2025,
  },
  {
    id: 40,
    name: "Championship",
    country: "England",
    season: 2025,
  },
  {
    id: 2,
    name: "UEFA Champions League",
    country: "Europe",
    season: 2025,
  },
];

/**
 * Array of just the league IDs for convenience
 */
export const LEAGUE_IDS = TRACKED_LEAGUES.map((league) => league.id);

/**
 * Match hours in UTC (when to run live match checks)
 * Covers 7:30 AM - 7:30 PM EST (with buffer)
 * 12 PM UTC = 7 AM EST
 * 1 AM UTC = 8 PM EST
 */
export const MATCH_HOURS_UTC = {
  start: 12, // 12 PM UTC = 7 AM EST
  end: 1, // 1 AM UTC (next day) = 8 PM EST
};



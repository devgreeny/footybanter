/**
 * TypeScript types matching the Swift Match model from APIFootballMatch.swift
 */

export interface MatchData {
  id: number;
  fixtureId: number;
  timestamp: number;
  date: string;
  
  // Fixture details
  status: string;
  statusLong: string;
  elapsed: number | null;
  
  // Teams
  homeTeamId: number;
  homeTeamName: string;
  homeTeamLogo: string;
  awayTeamId: number;
  awayTeamName: string;
  awayTeamLogo: string;
  
  // Score
  homeGoals: number | null;
  awayGoals: number | null;
  
  // League
  leagueId: number;
  leagueName: string;
  season: number;
  round: string | null;
  
  // Venue
  venueName: string | null;
  venueCity: string | null;
  
  // Events (for live matches)
  events?: MatchEvent[];
  
  // Timestamps
  lastUpdated: number;
}

export interface MatchEvent {
  time: number;
  teamId: number;
  teamName: string;
  player: string;
  type: string; // "Goal", "Card", "subst", "Var"
  detail: string; // "Normal Goal", "Yellow Card", etc.
}

/**
 * API-Football API response structure
 */
export interface APIFootballResponse {
  response: APIFootballFixture[];
}

export interface APIFootballEvent {
  time: {
    elapsed: number;
  };
  team: {
    id: number;
    name: string;
  };
  player: {
    name: string;
  };
  assist: {
    name: string | null;
  };
  type: string;
  detail: string;
}

export interface APIFootballFixture {
  fixture: {
    id: number;
    date: string;
    timestamp: number;
    status: {
      short: string;
      long: string;
      elapsed: number | null;
    };
    venue: {
      name: string | null;
      city: string | null;
    };
  };
  league: {
    id: number;
    name: string;
    season: number;
    round: string;
  };
  teams: {
    home: {
      id: number;
      name: string;
      logo: string;
    };
    away: {
      id: number;
      name: string;
      logo: string;
    };
  };
  goals: {
    home: number | null;
    away: number | null;
  };
  events?: APIFootballEvent[];
}

export interface SyncMetadata {
  lastFixtureSync: number;
  lastLiveSync: number;
  currentSeason: number;
  totalMatches: number;
  lastError: string | null;
}


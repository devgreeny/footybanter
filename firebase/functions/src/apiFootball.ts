/**
 * API-Football client wrapper for Cloud Functions
 * Handles all communication with the API-Football API
 */

import fetch from "node-fetch";
import {APIFootballResponse, APIFootballFixture} from "./types";
import * as functions from "firebase-functions";

const API_BASE_URL = "https://v3.football.api-sports.io";
const PREMIER_LEAGUE_ID = 39;
const CURRENT_SEASON = 2025;

/**
 * Get API key from Firebase environment config or environment variable
 */
function getApiKey(): string {
  // Try Firebase config first (for deployed functions)
  const apiKey = functions.config().apifootball?.key || process.env.API_FOOTBALL_KEY;
  if (!apiKey) {
    throw new Error(
      "API-Football key not configured. " +
      "Run: firebase functions:config:set apifootball.key=\"YOUR_KEY\" " +
      "or set API_FOOTBALL_KEY environment variable"
    );
  }
  return apiKey;
}

/**
 * Make a request to API-Football
 */
async function makeRequest(
  endpoint: string,
  params: Record<string, string>
): Promise<APIFootballResponse> {
  const apiKey = getApiKey();

  // Build URL with query parameters
  const url = new URL(API_BASE_URL + endpoint);
  Object.entries(params).forEach(([key, value]) => {
    url.searchParams.append(key, value);
  });

  console.log(`📡 API-Football Request: ${endpoint}`, params);

  const response = await fetch(url.toString(), {
    headers: {
      "x-rapidapi-host": "v3.football.api-sports.io",
      "x-rapidapi-key": apiKey,
    },
  });

  if (!response.ok) {
    throw new Error(
      `API-Football request failed: ${response.status} ${response.statusText}`
    );
  }

  const data = await response.json() as APIFootballResponse;
  console.log(`✅ API-Football Response: ${data.response.length} fixtures`);

  return data;
}

/**
 * Fetch all Premier League fixtures for the current season
 */
export async function getAllPremierLeagueFixtures(): Promise<APIFootballFixture[]> {
  console.log("🔍 Fetching all Premier League fixtures...");

  const response = await makeRequest("/fixtures", {
    league: PREMIER_LEAGUE_ID.toString(),
    season: CURRENT_SEASON.toString(),
  });

  console.log(`📦 Retrieved ${response.response.length} PL fixtures`);
  return response.response;
}

/**
 * Fetch only live Premier League matches
 */
export async function getLivePremierLeagueMatches(): Promise<APIFootballFixture[]> {
  console.log("🔴 Fetching live Premier League matches...");

  const response = await makeRequest("/fixtures", {
    league: PREMIER_LEAGUE_ID.toString(),
    season: CURRENT_SEASON.toString(),
    live: "all",
  });

  console.log(`⚽ Found ${response.response.length} live PL matches`);
  return response.response;
}

/**
 * Fetch fixtures for a specific date
 */
export async function getFixturesByDate(date: string): Promise<APIFootballFixture[]> {
  console.log(`📅 Fetching PL fixtures for ${date}...`);

  const response = await makeRequest("/fixtures", {
    league: PREMIER_LEAGUE_ID.toString(),
    season: CURRENT_SEASON.toString(),
    date: date, // Format: YYYY-MM-DD
  });

  console.log(`📦 Retrieved ${response.response.length} fixtures for ${date}`);
  return response.response;
}

/**
 * Generic function to fetch fixtures for any league
 */
export async function getLeagueFixtures(
  leagueId: number,
  season: number
): Promise<APIFootballFixture[]> {
  console.log(`🔍 Fetching fixtures for league ${leagueId}, season ${season}...`);

  const response = await makeRequest("/fixtures", {
    league: leagueId.toString(),
    season: season.toString(),
  });

  console.log(`✅ Fetched ${response.response.length} fixtures for league ${leagueId}`);
  return response.response;
}

/**
 * Generic function to fetch live matches for any league
 */
export async function getLiveLeagueMatches(
  leagueId: number
): Promise<APIFootballFixture[]> {
  console.log(`🔴 Fetching live matches for league ${leagueId}...`);

  const response = await makeRequest("/fixtures", {
    league: leagueId.toString(),
    live: "all",
  });

  console.log(`✅ Fetched ${response.response.length} live matches for league ${leagueId}`);
  return response.response;
}

/**
 * Fetch fixtures from multiple leagues sequentially (to respect rate limits)
 */
export async function getMultipleLeaguesFixtures(
  leagueIds: number[],
  season: number
): Promise<APIFootballFixture[]> {
  console.log(`📚 Fetching fixtures for ${leagueIds.length} leagues...`);
  const allFixtures: APIFootballFixture[] = [];
  const errors: {leagueId: number; error: string}[] = [];

  // Fetch sequentially to avoid rate limiting
  for (const leagueId of leagueIds) {
    try {
      const fixtures = await getLeagueFixtures(leagueId, season);
      allFixtures.push(...fixtures);

      // Small delay between requests to respect API rate limits
      await new Promise((resolve) => setTimeout(resolve, 500));
    } catch (error) {
      const errorMsg = error instanceof Error ? error.message : "Unknown error";
      console.error(`⚠️ Failed to fetch league ${leagueId}: ${errorMsg}`);
      errors.push({leagueId, error: errorMsg});
    }
  }

  if (errors.length > 0) {
    console.warn(`⚠️ Failed to fetch ${errors.length} leagues:`, errors);
  }

  console.log(`✅ Total fixtures from ${leagueIds.length} leagues: ${allFixtures.length}`);
  return allFixtures;
}

/**
 * Fetch live matches from multiple leagues sequentially
 */
export async function getMultipleLeaguesLiveMatches(
  leagueIds: number[]
): Promise<APIFootballFixture[]> {
  console.log(`🔴 Fetching live matches for ${leagueIds.length} leagues...`);
  const allMatches: APIFootballFixture[] = [];
  const errors: {leagueId: number; error: string}[] = [];

  // Fetch sequentially to avoid rate limiting
  for (const leagueId of leagueIds) {
    try {
      const matches = await getLiveLeagueMatches(leagueId);
      allMatches.push(...matches);

      // Small delay between requests
      await new Promise((resolve) => setTimeout(resolve, 500));
    } catch (error) {
      const errorMsg = error instanceof Error ? error.message : "Unknown error";
      console.error(`⚠️ Failed to fetch live matches for league ${leagueId}: ${errorMsg}`);
      errors.push({leagueId, error: errorMsg});
    }
  }

  if (errors.length > 0) {
    console.warn(`⚠️ Failed to fetch ${errors.length} leagues:`, errors);
  }

  console.log(`✅ Total live matches from ${leagueIds.length} leagues: ${allMatches.length}`);
  return allMatches;
}

/**
 * Fetch a specific fixture by ID
 * Used to get final status of finished matches
 */
export async function getFixtureById(fixtureId: number): Promise<APIFootballFixture | null> {
  console.log(`🔍 Fetching fixture ${fixtureId}...`);

  try {
    const response = await makeRequest("/fixtures", {
      id: fixtureId.toString(),
    });

    if (response.response.length === 0) {
      console.warn(`⚠️ Fixture ${fixtureId} not found`);
      return null;
    }

    console.log(`✅ Fetched fixture ${fixtureId} with status: ${response.response[0].fixture.status.short}`);
    return response.response[0];
  } catch (error) {
    const errorMsg = error instanceof Error ? error.message : String(error);
    console.error(`❌ Failed to fetch fixture ${fixtureId}: ${errorMsg}`);
    return null;
  }
}


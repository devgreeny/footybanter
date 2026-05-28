#!/usr/bin/env python3
"""
Export league team data WITH logos for all 6 leagues
Includes both league logos and team logos from API-Football
"""
import requests
import json
from datetime import datetime, timezone

# API-Football credentials
API_FOOTBALL_KEY = "6ab1a4953bac965175f67dea76e80938"
API_FOOTBALL_BASE = "https://v3.football.api-sports.io"
CURRENT_SEASON = 2025

# League IDs from API-Football
LEAGUES = {
    "Premier League": 39,
    "La Liga": 140,
    "Serie A": 135,
    "Bundesliga": 78,
    "Ligue 1": 61,
    "Championship": 40
}

def api_football_get(endpoint, params=None):
    """Make request to API-Football"""
    response = requests.get(
        f"{API_FOOTBALL_BASE}{endpoint}",
        headers={
            'x-rapidapi-host': 'v3.football.api-sports.io',
            'x-rapidapi-key': API_FOOTBALL_KEY
        },
        params=params or {}
    )
    response.raise_for_status()
    return response.json()

print("✅ API setup complete")
print(f"📊 Fetching data for {len(LEAGUES)} leagues with logos")

# Fetch all teams AND league info for each league
all_league_teams = {}

for league_name, league_id in LEAGUES.items():
    print(f"\n🔍 Fetching data for {league_name} (ID: {league_id})...")
    
    response = api_football_get("/teams", params={
        "league": league_id,
        "season": CURRENT_SEASON
    })
    
    teams = response.get('response', [])
    print(f"   Found {len(teams)} teams")
    
    # Also get league info to fetch logo
    league_response = api_football_get("/leagues", params={
        "id": league_id
    })
    
    league_logo = None
    league_country = None
    if league_response.get('response'):
        league_info = league_response['response'][0]
        league_logo = league_info.get('league', {}).get('logo')
        league_country = league_info.get('country', {}).get('name')
        print(f"   League logo: {league_logo}")
    
    # Store team data with logos
    all_league_teams[league_name] = {
        "league_id": league_id,
        "league_logo": league_logo,
        "country": league_country,
        "teams": [
            {
                "id": team['team']['id'],
                "name": team['team']['name'],
                "code": team['team']['code'],
                "logo": team['team']['logo'],
                "country": team['team']['country']
            }
            for team in teams
        ]
    }
    
    # Preview first 2 teams with logos
    for i, team in enumerate(all_league_teams[league_name]['teams'][:2]):
        print(f"   {i+1}. {team['name']} - Logo: {team['logo'][:50]}...")
    
    if len(teams) > 2:
        print(f"   ... and {len(teams) - 2} more")

print("\n✅ All team and league data fetched!")

# Export to JSON file
export_data = {
    "exported_at": datetime.now(timezone.utc).isoformat(),
    "season": CURRENT_SEASON,
    "leagues": all_league_teams
}

output_file = "league_teams_data.json"
with open(output_file, 'w', encoding='utf-8') as f:
    json.dump(export_data, f, indent=2, ensure_ascii=False)

print(f"\n✅ Exported team and league data to {output_file}")
print(f"\n📊 Summary:")
for league_name, data in all_league_teams.items():
    print(f"   {league_name}: {len(data['teams'])} teams")
    print(f"      League Logo: {data['league_logo']}")

# Calculate total teams
total_teams = sum(len(data['teams']) for data in all_league_teams.values())
print(f"\n🎯 Total teams across all leagues: {total_teams}")
print(f"🖼️  All teams include logo URLs")
print(f"🏆 All leagues include logo URLs")


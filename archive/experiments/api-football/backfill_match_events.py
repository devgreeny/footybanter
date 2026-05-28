#!/usr/bin/env python3
"""
Backfill Match Events Script
Fetches all Premier League matches from the 2024-25 season and populates Firestore with deduplicated events.
"""

import requests
import json
from datetime import datetime, timezone
import time
import sys

# Try to import tqdm for progress bars
try:
    from tqdm import tqdm
except ImportError:
    print("Installing tqdm for progress bars...")
    import subprocess
    subprocess.check_call([sys.executable, '-m', 'pip', 'install', 'tqdm', '-q'])
    from tqdm import tqdm

import firebase_admin
from firebase_admin import credentials, firestore

# ============== CONFIG ==============
API_KEY = "6ab1a4953bac965175f67dea76e80938"
SEASON = 2024  # 2024-25 season

# Top 5 leagues + Championship + UCL
LEAGUES = {
    39: "Premier League",
    140: "La Liga",
    78: "Bundesliga",
    135: "Serie A",
    61: "Ligue 1",
    40: "Championship",
    2: "Champions League",
}

RATE_LIMIT_DELAY = 0.5  # seconds between API calls
# ====================================

BASE_URL = 'https://v3.football.api-sports.io'
HEADERS = {
    'x-apisports-key': API_KEY,
    'x-rapidapi-host': 'v3.football.api-sports.io'
}


def is_valid_player(name):
    """Check if player name is valid (not a placeholder)"""
    if not name:
        return False
    return name not in ['Player', 'Unknown', 'N/A', '']


def fetch_match_events(match_id):
    """Fetch events for a single match from API"""
    response = requests.get(
        f'{BASE_URL}/fixtures/events',
        headers=HEADERS,
        params={'fixture': match_id}
    )
    return response.json().get('response', [])


def main():
    print("\n" + "="*60)
    print("🏟️  MATCH EVENTS BACKFILL SCRIPT")
    print(f"   Season: {SEASON}-{SEASON+1}")
    print(f"   Leagues: {', '.join(LEAGUES.values())}")
    print("="*60 + "\n")

    # Initialize Firebase
    print("🔥 Connecting to Firebase...")
    if not firebase_admin._apps:
        cred = credentials.Certificate('../firebase/serviceAccountKey.json')
        firebase_admin.initialize_app(cred)
    db = firestore.client()
    print("✅ Connected to Firestore\n")

    # Fetch all finished matches from all leagues
    all_matches = []
    print(f"📥 Fetching finished matches from {len(LEAGUES)} leagues...")
    
    for league_id, league_name in tqdm(LEAGUES.items(), desc="Fetching leagues", unit="league"):
        response = requests.get(
            f'{BASE_URL}/fixtures',
            headers=HEADERS,
            params={'league': league_id, 'season': SEASON, 'status': 'FT'}
        )
        matches = response.json().get('response', [])
        all_matches.extend(matches)
        time.sleep(0.3)  # Small delay between league fetches
    
    print(f"✅ Found {len(all_matches)} total finished matches\n")

    if not all_matches:
        print("❌ No matches found. Check API key or season.")
        return

    # Stats
    total_events = 0
    updated_events = 0
    new_events = 0
    matches_with_events = 0

    # Process each match
    print("🔄 Processing matches and fetching events...\n")
    
    for match in tqdm(all_matches, desc="Processing", unit="match"):
        match_id = match['fixture']['id']
        home_team = match['teams']['home']
        away_team = match['teams']['away']
        
        # Fetch events for this match
        api_events = fetch_match_events(match_id)
        
        # Filter to goals and red cards only
        key_events = [
            e for e in api_events 
            if e['type'] == 'Goal' or (e['type'] == 'Card' and e['detail'] == 'Red Card')
        ]
        
        if not key_events:
            time.sleep(RATE_LIMIT_DELAY)
            continue
        
        matches_with_events += 1
        
        # Sort by minute
        key_events.sort(key=lambda e: e['time']['elapsed'] or 0)
        running_score = {'home': 0, 'away': 0}
        
        for event in key_events:
            minute = event['time']['elapsed'] or 0
            player = event['player']['name'] if event.get('player') else None
            assist = event['assist']['name'] if event.get('assist') and event['assist'].get('name') else None
            
            # Clean placeholder names
            if player in ['Player', 'Unknown', 'N/A']:
                player = None
            if assist in ['Player', 'Unknown', 'N/A']:
                assist = None
            
            event_type = 'goal' if event['type'] == 'Goal' else 'card'
            
            # Update running score for goals
            if event_type == 'goal':
                if event['team']['id'] == home_team['id']:
                    running_score['home'] += 1
                else:
                    running_score['away'] += 1
                desc = f"Goal by {player}" if player else 'Goal'
                if assist:
                    desc += f", Assisted by {assist}"
            else:
                desc = f"{event.get('detail', 'Card')} - {player}" if player else event.get('detail', 'Card')
            
            # Generate deduplication-friendly ID
            event_id = f"{match_id}_{event_type}_{minute}_0"
            
            doc_ref = db.collection('matchEvents').document(event_id)
            existing = doc_ref.get()
            
            if existing.exists:
                existing_data = existing.to_dict()
                # Update only if new event has player info and old doesn't
                if is_valid_player(player) and not is_valid_player(existing_data.get('player')):
                    doc_ref.update({
                        'player': player,
                        'assist': assist,
                        'description': desc
                    })
                    updated_events += 1
            else:
                doc_ref.set({
                    'id': event_id,
                    'matchId': match_id,
                    'minute': minute,
                    'eventType': event_type,
                    'description': desc,
                    'teamId': event['team']['id'],
                    'teamName': event['team']['name'],
                    'player': player,
                    'assist': assist,
                    'homeScore': running_score['home'],
                    'awayScore': running_score['away'],
                    'detail': event.get('detail'),
                    'banterCount': 0,
                    'timestamp': datetime.now(timezone.utc)
                })
                new_events += 1
            
            total_events += 1
        
        # Rate limiting
        time.sleep(RATE_LIMIT_DELAY)

    # Summary
    print("\n" + "="*60)
    print("🎉 BACKFILL COMPLETE!")
    print("="*60)
    print(f"📊 Leagues processed:    {len(LEAGUES)}")
    print(f"📊 Matches processed:    {len(all_matches)}")
    print(f"📊 Matches with events:  {matches_with_events}")
    print(f"📊 Total events:         {total_events}")
    print(f"   ├─ New events:        {new_events}")
    print(f"   └─ Updated events:    {updated_events}")
    print("="*60 + "\n")


if __name__ == "__main__":
    main()


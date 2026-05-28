#!/usr/bin/env python3
"""
Fetch historical odds from The Odds API for Premier League
API Docs: https://the-odds-api.com/
"""

import requests
import json
import time
from datetime import datetime, timedelta

# Your API key
API_KEY = '448a675c7e2c3b090fbda79d1353f228'
BASE_URL = 'https://api.the-odds-api.com/v4'

# Premier League sport key
SPORT = 'soccer_epl'  # English Premier League

def check_quota():
    """Check remaining API quota"""
    response = requests.get(
        f'{BASE_URL}/sports',
        params={'apiKey': API_KEY}
    )
    
    if response.status_code == 200:
        remaining = response.headers.get('x-requests-remaining')
        used = response.headers.get('x-requests-used')
        print(f"📊 API Quota: {used} used, {remaining} remaining")
        return int(remaining) if remaining else 0
    else:
        print(f"❌ Error checking quota: {response.status_code}")
        return 0

def fetch_historical_odds(date, regions='us,uk', markets='h2h'):
    """
    Fetch historical odds for a specific date
    
    Args:
        date: datetime object or ISO string
        regions: Comma-separated list of regions (us, uk, eu, au)
        markets: Comma-separated list of markets (h2h = home/draw/away)
    """
    if isinstance(date, datetime):
        date_str = date.strftime('%Y-%m-%dT12:00:00Z')
    else:
        date_str = date
    
    params = {
        'apiKey': API_KEY,
        'regions': regions,
        'markets': markets,
        'oddsFormat': 'decimal',
        'dateFormat': 'iso'
    }
    
    # For historical odds, we need to use the historical endpoint
    # Note: The Odds API only provides historical odds for the past 3 days on free tier
    # For older data, you need a paid subscription
    
    url = f'{BASE_URL}/sports/{SPORT}/odds-history/'
    params['date'] = date_str
    
    response = requests.get(url, params=params)
    
    if response.status_code == 200:
        return response.json()
    else:
        print(f"❌ Error fetching odds for {date_str}: {response.status_code}")
        print(f"   Response: {response.text}")
        return None

def fetch_upcoming_odds(regions='us,uk', markets='h2h'):
    """Fetch current upcoming match odds"""
    params = {
        'apiKey': API_KEY,
        'regions': regions,
        'markets': markets,
        'oddsFormat': 'decimal',
        'dateFormat': 'iso'
    }
    
    url = f'{BASE_URL}/sports/{SPORT}/odds/'
    response = requests.get(url, params=params)
    
    if response.status_code == 200:
        data = response.json()
        print(f"✅ Fetched odds for {len(data)} upcoming matches")
        return data
    else:
        print(f"❌ Error fetching upcoming odds: {response.status_code}")
        return None

def parse_odds_to_format(api_response):
    """Parse The Odds API response into our format"""
    matches = []
    
    for event in api_response:
        match_data = {
            'match_id': event['id'],
            'date': event['commence_time'][:10],
            'home_team': event['home_team'],
            'away_team': event['away_team'],
            'league': 'Premier League',
            'markets': {'1x2': {}}
        }
        
        # Parse bookmaker odds
        for bookmaker in event.get('bookmakers', []):
            bookmaker_name = bookmaker['title']
            
            for market in bookmaker.get('markets', []):
                if market['key'] == 'h2h':  # Home/Draw/Away
                    outcomes = market['outcomes']
                    
                    # Map to 1X2 format
                    odds_dict = {}
                    for outcome in outcomes:
                        if outcome['name'] == event['home_team']:
                            odds_dict['1'] = outcome['price']
                        elif outcome['name'] == event['away_team']:
                            odds_dict['2'] = outcome['price']
                        elif outcome['name'] == 'Draw':
                            odds_dict['X'] = outcome['price']
                    
                    match_data['markets']['1x2'][bookmaker_name] = odds_dict
        
        matches.append(match_data)
    
    return matches

def main():
    """Fetch odds data for testing"""
    print("=" * 70)
    print("🎲 FETCHING PREMIER LEAGUE ODDS FROM THE ODDS API")
    print("=" * 70)
    
    # Check quota
    remaining = check_quota()
    
    if remaining < 10:
        print("\n⚠️  WARNING: Low API quota remaining!")
        print("   Consider upgrading or waiting for quota reset")
        return
    
    print("\n📅 Fetching upcoming match odds...")
    print("-" * 70)
    
    # Fetch upcoming odds (this is what we can get on free tier)
    upcoming_odds = fetch_upcoming_odds()
    
    if upcoming_odds:
        parsed_odds = parse_odds_to_format(upcoming_odds)
        
        # Save to file
        output_file = 'odds_upcoming.json'
        with open(output_file, 'w') as f:
            json.dump(parsed_odds, f, indent=2)
        
        print(f"\n✅ Saved {len(parsed_odds)} matches to {output_file}")
        
        # Show sample
        if parsed_odds:
            sample = parsed_odds[0]
            print(f"\n📊 Sample Match:")
            print(f"   {sample['home_team']} vs {sample['away_team']}")
            print(f"   Date: {sample['date']}")
            print(f"   Bookmakers: {len(sample['markets']['1x2'])}")
            
            if sample['markets']['1x2']:
                first_bookmaker = list(sample['markets']['1x2'].keys())[0]
                odds = sample['markets']['1x2'][first_bookmaker]
                print(f"   {first_bookmaker} odds: H:{odds.get('1', 'N/A')} D:{odds.get('X', 'N/A')} A:{odds.get('2', 'N/A')}")
    
    print("\n" + "=" * 70)
    print("📝 IMPORTANT NOTES:")
    print("=" * 70)
    print("• The Odds API free tier only provides upcoming odds")
    print("• Historical odds require a paid subscription ($99+/month)")
    print("• For backtesting, we have 3 options:")
    print("  1. Use sample generated data (already created)")
    print("  2. Collect upcoming odds daily and build history")
    print("  3. Upgrade to paid tier for full historical access")
    print("\n🎯 For now, let's use sample data for backtesting!")

if __name__ == "__main__":
    main()








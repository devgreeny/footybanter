#!/usr/bin/env python3
"""
Generate realistic sample bookmaker odds data for testing the betting model.
Based on typical Premier League odds patterns.
"""

import json
import random
from datetime import datetime, timedelta

def generate_realistic_odds(home_strength, away_strength):
    """
    Generate realistic 1X2 odds based on team strengths.
    Strength scale: 1 (weak) to 10 (strong)
    """
    # Calculate base probabilities
    strength_diff = home_strength - away_strength
    home_advantage = 0.15  # 15% home advantage
    
    # Base home win probability
    base_home_prob = 0.5 + (strength_diff * 0.05) + home_advantage
    base_home_prob = max(0.2, min(0.8, base_home_prob))  # Clamp between 20-80%
    
    # Draw probability (usually 25-30%)
    draw_prob = 0.27 + random.uniform(-0.03, 0.03)
    
    # Away win probability
    away_prob = 1 - base_home_prob - draw_prob
    
    # Convert to decimal odds (with bookmaker margin ~5%)
    margin = 1.05
    home_odds = (1 / base_home_prob) * margin
    draw_odds = (1 / draw_prob) * margin
    away_odds = (1 / away_prob) * margin
    
    # Add slight randomness across bookmakers
    bookmakers = {
        'Bet365': {
            '1': round(home_odds + random.uniform(-0.05, 0.05), 2),
            'X': round(draw_odds + random.uniform(-0.05, 0.05), 2),
            '2': round(away_odds + random.uniform(-0.05, 0.05), 2)
        },
        'William Hill': {
            '1': round(home_odds + random.uniform(-0.08, 0.08), 2),
            'X': round(draw_odds + random.uniform(-0.08, 0.08), 2),
            '2': round(away_odds + random.uniform(-0.08, 0.08), 2)
        },
        'Pinnacle': {
            '1': round(home_odds + random.uniform(-0.03, 0.03), 2),
            'X': round(draw_odds + random.uniform(-0.03, 0.03), 2),
            '2': round(away_odds + random.uniform(-0.03, 0.03), 2)
        },
        'Unibet': {
            '1': round(home_odds + random.uniform(-0.06, 0.06), 2),
            'X': round(draw_odds + random.uniform(-0.06, 0.06), 2),
            '2': round(away_odds + random.uniform(-0.06, 0.06), 2)
        }
    }
    
    return bookmakers

# Team strength ratings (1-10 scale)
TEAM_STRENGTHS = {
    'Manchester City': 9.5,
    'Arsenal': 8.5,
    'Liverpool': 8.5,
    'Chelsea': 7.5,
    'Manchester United': 7.0,
    'Tottenham': 7.0,
    'Newcastle': 6.5,
    'Aston Villa': 6.5,
    'Brighton': 6.0,
    'West Ham': 5.5,
    'Fulham': 5.0,
    'Crystal Palace': 5.0,
    'Brentford': 5.0,
    'Nottingham Forest': 4.5,
    'Everton': 4.5,
    'Bournemouth': 4.5,
    'Wolves': 4.0,
    'Leicester': 4.0,
    'Ipswich': 3.5,
    'Southampton': 3.0
}

teams = list(TEAM_STRENGTHS.keys())

def generate_season_fixtures(season_name, num_matches=380):
    """Generate a season's worth of fixtures with odds"""
    fixtures = []
    
    # Start date (adjust for each season)
    if season_name == "2022-2023":
        start_date = datetime(2022, 8, 5)
    elif season_name == "2023-2024":
        start_date = datetime(2023, 8, 11)
    else:  # 2024-2025
        start_date = datetime(2024, 8, 16)
    
    current_date = start_date
    match_id = 1
    
    # Generate round-robin fixtures
    for _ in range(num_matches):
        # Pick two different teams
        home_team, away_team = random.sample(teams, 2)
        
        home_strength = TEAM_STRENGTHS[home_team]
        away_strength = TEAM_STRENGTHS[away_team]
        
        bookmaker_odds = generate_realistic_odds(home_strength, away_strength)
        
        fixture = {
            'match_id': f'PL_{season_name}_{match_id}',
            'date': current_date.strftime('%Y-%m-%d'),
            'home_team': home_team,
            'away_team': away_team,
            'league': 'Premier League',
            'season': season_name,
            'markets': {
                '1x2': bookmaker_odds
            }
        }
        
        fixtures.append(fixture)
        
        # Advance date (matches roughly every 3-4 days on average)
        current_date += timedelta(days=random.randint(2, 7))
        match_id += 1
    
    return fixtures

def main():
    """Generate sample odds for all 3 seasons"""
    
    print("🎲 Generating realistic sample bookmaker odds data...")
    print("=" * 70)
    
    seasons = ["2022-2023", "2023-2024", "2024-2025"]
    
    for season in seasons:
        print(f"\n📅 Generating {season} season...")
        fixtures = generate_season_fixtures(season, num_matches=380)
        
        output_file = f"odds_{season.split('-')[0]}.json"
        with open(output_file, 'w') as f:
            json.dump(fixtures, f, indent=2)
        
        print(f"   ✅ Generated {len(fixtures)} fixtures")
        print(f"   💾 Saved to: {output_file}")
        
        # Show sample
        sample = fixtures[0]
        home_odds_avg = sum(book['1'] for book in sample['markets']['1x2'].values()) / 4
        print(f"   📊 Sample: {sample['home_team']} vs {sample['away_team']}")
        print(f"      Home odds: {home_odds_avg:.2f}")
    
    print("\n" + "=" * 70)
    print("✅ Sample odds data generated!")
    print("\n💡 These are realistic odds based on:")
    print("   • Team strength ratings")
    print("   • Home advantage factor")
    print("   • Typical bookmaker margins")
    print("   • Variance across different bookmakers")
    print("\n🎯 Use these to test your betting model integration!")

if __name__ == "__main__":
    main()








Feature: Homepage
  As a visitor
  I want to see the homepage
  So that I know the app is running

  Background:
    Given OmniAuth is in test mode

  Scenario: Visiting the homepage when not logged in
    When I visit the homepage
    Then I should see "Sign in to connect with people near you using location-based chat"
    And I should see "Sign in with Google"

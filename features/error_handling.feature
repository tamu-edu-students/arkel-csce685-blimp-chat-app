Feature: Error Handling
  As a user
  I want proper error handling
  So that the application handles edge cases gracefully

  Background:
    Given OmniAuth is in test mode

  Scenario: Accessing chat without login shows error
    Given I am logged out
    When I visit "/chat"
    Then I should be redirected to the homepage


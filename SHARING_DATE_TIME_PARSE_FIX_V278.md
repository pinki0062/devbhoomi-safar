# v278 Sharing Taxi date/time parsing fix

Accepts ISO YYYY-MM-DD and Indian DD/MM/YYYY or DD-MM-YYYY; parses 8 AM, 8:00 AM and 08:00; strictly validates calendar dates. Source-level fix only; backend RPC and Maps still need live/device testing.

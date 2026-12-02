# Two-user scripts

Node scripts used for the real-backend evidence in the Connect Me reports. They read the synthetic test accounts from the
backend's git-ignored `.env.local-test-accounts` and the seeded demo travelers; no secret is stored here.

```
npm install @microsoft/signalr
node e2e.mjs        # request, accept, SignalR event, messages, privacy checks
node pair.mjs demo.maria@example.test   # connect the test traveler with a demo traveler
node push.mjs demo.maria@example.test "text"   # send a message as that traveler
```
They need the backend running at https://localhost:7120 with `ConnectMe:SignalR:Enabled` (the local run script does this).
`NODE_TLS_REJECT_UNAUTHORIZED=0` is set inside the scripts only because the local dev certificate is self-signed.

# PlantUML sequence diagrams

These are deliberately small, scenario-focused diagrams. The phone app is the
main system actor. A diagram states its precondition instead of repeating login
or startup exchanges that already happened in an earlier scenario.

Suggested reading order:

1. [First login and device registration](01-first-login.puml)
2. [App startup with an existing session](02-app-startup.puml)
3. [Discover and check one phone image](03-check-phone-media.puml)
4. [Upload one image](04-upload-image.puml)
5. [Resume an interrupted video upload](05-resume-video-upload.puml)
6. [Process media and report status](06-process-and-status.puml)

The diagrams distinguish the Flutter frontend running on the phone from the
Rust backend running on Home Cloud. Caddy is omitted where it would only repeat
transparent request forwarding.

If PlantUML is installed, render a diagram with:

```bash
plantuml docs/diagrams/01-first-login.puml
```


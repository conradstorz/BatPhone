# QUICKSTART (1 page)

1) Copy zip to your Pi, unzip:
   ```bash
   unzip batphone-asterisk.zip -d batphone-asterisk
   cd batphone-asterisk/scripts
   ./install.sh
   ```
   (You’ll be prompted for extension passwords.)

2) Configure ATAs:
   - Registrar: <Pi IP>
   - 101 / <pass for 101>
   - 102 / <pass for 102>
   - On 101's ATA: Off Hook Auto-Dial = 102  (or Dial Plan: (<:102>S0))

3) Verify:
   ```bash
   sudo asterisk -rvvvvv
   pjsip show endpoints
   pjsip show contacts
   dialplan show batphone
   ```

4) Test:
   Pick up Phone A → Phone B rings.

# Attribution

Snoop is new code. It does not contain source code from other WHOOP projects.

The facts about the WHOOP Bluetooth protocol (identifiers, frame layout, command numbers and record
layouts) come from the protocol documents of the NOOP project
([ryanbr/noop](https://github.com/ryanbr/noop), a fork of muftiarfan/noop), which the community
found by study of their own bands. Some constants of the recovery and strain estimates follow the
methods that the NOOP analytics document describes. Thank you to the people who did that work.

Published methods that the scores use:

- Heart rate variability (RMSSD): Task Force of the European Society of Cardiology, 1996.
- Removal of bad heartbeat intervals: Malik et al., 1989.
- Heart rate reserve: Karvonen, 1957. Zone load: Edwards, 1993 (used on heart rate reserve).
- Maximum heart rate: Tanaka et al., 2001.
- Energy: Keytel et al., 2005, and the revised Harris-Benedict equation.

WHOOP is a trademark of WHOOP, Inc. Snoop is not affiliated with, or approved by, WHOOP, Inc.
Snoop is not a medical device. Do not use its values for diagnosis or treatment.

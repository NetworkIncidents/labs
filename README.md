# Network Incidents labs

The labs from the Network Incidents videos, to run on your own computer: break them, find the fault, fix it.
Each folder is one episode's lab, built with containerlab: `cd` into it and run `./lab.sh up`.

Install Docker and containerlab first: https://networkincidents.ca/run-the-labs/

| Lab | Video |
|---|---|
| [001 · Ping works, websites don't](001-ping-works-websites-dont/) | https://youtu.be/Q-ZxXCEbYa4 |
| [002 · Device can't leave its subnet](002-cant-leave-subnet/) | https://youtu.be/4ae13T5MHI4 |
| [003 · Self-hosted app works at home, not from outside](003-works-at-home-not-outside/) | https://youtu.be/VlzxDQT03O8 |
| [004 · Split into VLANs, now nothing talks](004-vlans-nothing-talks/) | https://youtu.be/v0yr-NPCG00 |
| [005 · Every edge fails at once](005-every-edge-fails-at-once/) | https://youtu.be/CWrIl4Byc5k |
| [006 · A new printer on the home network](006-two-devices-one-ip/) | https://youtu.be/OA4BazNJ3xQ |
| [007 · Some devices reach the NAS, some can't](007-some-devices-reach-it/) | https://youtu.be/GHnEIYSB8rs |
| [008 · New devices can't connect](008-new-devices-cant-connect/) | https://youtu.be/3qHZXKZ8h3k |
| [009 · OSPF stuck in Exchange](009-ospf-exstart/) | https://youtu.be/QgCYu0Gz1CQ |
| [010 · A strange address, and no internet](010-wrong-address-no-internet/) | https://youtu.be/IYeL-f-THcE |
| [012 · A name that resolves to nothing](012-name-resolves-to-nothing/) | https://youtu.be/9TRUjkbSCUc |
| [013 · After an automated policy change](013-route-leak-one-line/) | https://youtu.be/31cBmA9SZQI |
| [014 · Every clock agrees on 2006](014-clocks-agree-on-2006/) | https://youtu.be/RxSKxE_NDV4 |
| [015 · Waiting calls sink it](015-waiting-calls-sink-it/) | https://youtu.be/wutnbboI2sI |
| [016 · One empty flag](016-empty-flag-withdraws-all/) | https://youtu.be/-bqSVs-a7Y0 |
| [101 · dig, explained](101-dig-explained/) | https://youtu.be/OUhudvNqb-o |
| [102 · curl, explained](102-curl-explained/) | https://youtu.be/XxfnwzI9b-8 |
| [103 · ping, explained](103-ping-explained/) | https://youtu.be/-HAAZJld9kg |
| [104 · ip addr and ip route, explained](104-ip-addr-route-explained/) | https://youtu.be/ODhnj1IHtto |
| [105 · ip neigh, explained](105-ip-neigh-explained/) | https://youtu.be/VOgZlYDrgV4 |
| [106 · The OSI model in one real packet](106-osi-one-packet/) | https://youtu.be/5Eoc3mwtf6Y |
| [107 · Subnetting, explained](107-subnetting-explained/) | https://youtu.be/jlJwVhE4WSI |
| [108 · DHCP, explained](108-dhcp-explained/) | https://youtu.be/zGzZokjH_qM |
| [109 · The TCP handshake, captured](109-tcp-handshake/) | https://youtu.be/4B2khJ_2EU8 |

Every lab is tested weekly by GitHub Actions (up, break, fix, down; explainer labs: up, down). Labs numbered
1xx are explainer playgrounds: nothing is broken, they are for trying the commands from the video. MIT licence:
see LICENSE.

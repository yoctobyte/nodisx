---
id: 0010
type: feature
area: install
prio: 70
parent: 0001
blocked-by:
owner: nodisx
created: 2026-12-22
summary: Ask for a root password (or a user and its password) during the install; today both userlands leave root without one
---

# 0010 A root password at install

Both userlands leave root without a password on the installed system
(Alpine because its packages ship it so). The install asks for one, or for
a user with sudo/doas and a password, as one of the choices (0009). An
answer file takes it as a hash (ROOT_PASSWORD_HASH=), never in clear. An
answer file with neither ROOT_PASSWORD_HASH= nor SSH_KEY= is refused at
the start (--plan says so too): a locked root with no key would leave a
machine nobody can log in to. With only SSH_KEY=, root's password stays
locked and the summary says that login is by that key only.

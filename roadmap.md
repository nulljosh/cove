# Cove roadmap

The road to "Facebook level", in order. Each pass takes the top unchecked item, lands it with a test, and checks it off. Anything that fails the test in SOUL.md gets crossed out, not built.

## Done
- [x] Soul and rules
- [x] Profiles, handles, bios
- [x] Friend requests, two yeses
- [x] Posts, likes shown as names, replies
- [x] Friends-only feed, newest first, "all caught up"
- [x] Find people by name or handle
- [x] Block a person: neither can find, ask or see the other
- [x] Report a post, reply or person, and a reading room where staff dismiss, remove, pause or remove the account
- [x] Limits: 30 posts and 120 replies an hour, 30 friend requests and 30 reports a day
- [x] No means no: a request that was turned down can't be sent again, and the asker isn't told
- [x] Download everything I wrote, and delete my account for real
- [x] Edit a post, marked as edited
- [x] News: a like, a reply, a yes, from friends only, read from rows that already exist
- [x] Messages between two friends, reportable by the person who got them
- [x] Find folded into Friends, so the bar fits a phone
- [x] Photos on posts, up to four, shrunk in the page so where they were taken is stripped; friends only
- [x] Profile pictures
- [x] Groups: up to 50 people, one shared feed, joined by a friend's invite and your yes
- [x] Events: a date, a place, who's coming by name, for invited friends or one group
- [x] Close friends: mark a post for the friends you picked; they aren't told, and nobody sees the list
- [x] Invite a friend by link: one use, one week, and they still have to say yes
- [x] Birthdays: the day only, never the year, shown to friends if you choose to share it
- [x] Installable on a phone: add to home screen, opens with no signal, keeps nothing private on the device
- [x] Mute: keep a friend, keep their posts out of your feed; they aren't told
- [x] Photos in messages: one a message, only the two of you, gone when the message is deleted
- [x] Saved posts: keep a post to find again; only you know
- [x] On this day: your own posts from this date in earlier years, shown only to you
- [x] Search posts: the Friends search also finds posts you can already see
- [x] Pinned post: keep one of your own posts at the top of your page
- [x] Links: web addresses in posts, replies, messages and events open as links, with no previews and no referrer
- [x] Photos page: every photo a friend has posted, in one grid on their page
- [x] Edit a reply: fix your own reply; it is marked edited
- [x] Send a post: pass a post to a friend in a message, only if they could already see it
- [x] Polls: two to four answers on a post; who picked what is shown by name, never as a tally
- [x] Fuller download: the file of everything you wrote now has your polls, picks, photos, groups and lists
- [x] Where you live: an optional line on your page, seen only by friends
- [x] Edit a message: fix the words of something you sent; it is marked edited
- [x] Post page: News and passed-along posts open the post itself
- [x] Photo descriptions, for a friend who can't see the photo
- [x] Hide a group from Home without leaving it (nobody is told)
- [x] Add an event to your calendar (a file made on the device, no names in it)
- [x] Drafts: an unsent post or message is kept on the device, never on the server
- [x] Find words in one chat
- [x] Friends since, on a friend's page
- [x] @name links to a person; a friend named in a post or reply sees it in News
- [x] Guests hear in News when an event's time or place changes
- [x] Invite answers in News
- [x] Poll answers in News, and a Close friends filter on the feed (still newest first)
- [x] Swipe between photos on a phone (2027-01-01)
- [x] Coming back to the app after a while shows what's new, never over something half written (2027-01-01)
- [x] Long names, words and poll answers wrap on a phone (2027-01-01)
- [x] Back closes an open photo instead of leaving it stuck over the next page (2027-01-01)

## Before anyone real signs up
- [x] First deploy: D1, cove.jaybulb.com (2027-01-01)
- [x] Own repo, out of labs (2027-01-01)
- [ ] Move photos to R2 once it is switched on for the account (until then D1, 200 MB a person)
- [x] Tell staff a report is waiting (2027-01-01)

## Then
- [ ] Real iPhone and Android apps
  - [x] iPhone, first slice: sign in, feed, post, like, reply, report, block (2027-01-01)
  - [x] iPhone: friends and chat (2027-01-01)
  - [x] iPhone: add photos to a post (2027-01-02)
  - [x] iPhone: app icon (2027-01-02)
  - [x] iPhone on TestFlight (2027-01-02): upload with scripts/appstore.sh and `asc builds upload --app 6855395894`
  - [x] iPhone: events, and saying you're going (2027-01-02)
  - [x] iPhone: News (2027-01-02)
  - [x] iPhone: friend pages, with mute and message (2027-01-02)
  - [x] iPhone: groups (2027-01-02)
  - [ ] iPhone on the App Store
  - [ ] Android
- [x] Forgotten password (2027-01-01)
- [x] Change password from your own page (2027-01-01)
- [ ] Sign in with Apple, once jaybulb-api has it on the web

## Never
- ~~Ranked feed~~, ~~ads~~, ~~follower counts~~, ~~people you may know~~, ~~streaks~~, ~~public pages for brands~~, ~~a marketplace~~

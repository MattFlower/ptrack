# The ptrack API

Other programs can create and change issues at `/graphql`. It uses the issue-tracking part of [Linear's API](https://linear.app/developers/graphql): the same queries, fields and errors. A program made for Linear works with ptrack once you change its address and its key, unless it uses something listed under [What is different](#what-is-different).

## Create an issue

Click your name in ptrack, create an API key, and send it in the `Authorization` header:

```sh
curl http://localhost:7878/graphql \
  -H "Authorization: $PTRACK_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "query": "mutation($input: IssueCreateInput!) { issueCreate(input: $input) { success issue { id identifier url } } }",
    "variables": { "input": { "teamId": "PT", "title": "The nightly backup failed", "priority": 2, "labelIds": ["Bug"] } }
  }'
```

```json
{"data":{"issueCreate":{"success":true,"issue":{"id":"0f8c…","identifier":"PT-12","url":"http://localhost:7878/issue/PT-12"}}}}
```

Only `teamId` and `title` are required. Wherever Linear wants an id, ptrack also takes a name: a team's key, a status, a person, a project, a label, or an issue's identifier. The names have to exist. `"me"` is the person the key belongs to.

If your program may send the same request twice, for example after a timeout, give the issue an `id` of your own (a UUID). The second request then fails and doesn't create another issue.

## More examples

These are the `query` part of a request.

```graphql
# Finish an issue and say why. Null clears a field, and fields you leave out stay.
mutation {
  issueUpdate(id: "PT-12", input: { stateId: "Done", assigneeId: null }) { success }
  commentCreate(input: { issueId: "PT-12", body: "Fixed by the new disk." }) { success }
}

# Attach a link. Sending the same url again updates the attachment.
mutation {
  attachmentCreate(input: { issueId: "PT-12", url: "https://example.com/pr/7", title: "PR 7", subtitle: "Merged" }) { success }
}

# Only make sure that a link is there. One that already is keeps its subtitle and metadata.
mutation {
  attachmentLinkURL(issueId: "PT-12", url: "https://example.com/pr/7") { success }
}

# My unfinished bugs, 50 at a time.
query($after: String) {
  issues(
    first: 50
    after: $after
    orderBy: updatedAt
    filter: { assignee: { isMe: { eq: true } }, labels: { name: { eq: "Bug" } }, state: { type: { nin: ["completed", "canceled"] } } }
  ) {
    nodes { identifier title state { name } }
    pageInfo { hasNextPage endCursor }
  }
}
```

With Linear's own SDK:

```js
import { LinearClient } from "@linear/sdk";

const tracker = new LinearClient({ apiKey: process.env.PTRACK_KEY, apiUrl: "http://localhost:7878/graphql" });
await tracker.createIssue({ teamId: "PT", title: "Made with Linear's SDK" });
```

To show a picture, send the file to `/api/images` with the same key and put the address it returns in a description or comment as `![name](address)`:

```sh
curl -H "Authorization: $PTRACK_KEY" --data-binary @shot.png http://localhost:7878/api/images
```

## Triage

A team that uses triage reviews issues from outside before they join its own. `Team.triageEnabled` says whether it does, and `Team.triageIssueState` is where those issues wait: a state of the type `triage`. Teams without triage don't have that state.

A key counts as the person it belongs to. If they are a member of the team, `issueCreate` works as usual. If not, or if the request has `createAsUser`, the issue starts in triage, even when it asks for another `stateId`. Ask for `state { type }` in the answer if your program needs to know.

Lists include issues in triage, as at Linear. This leaves them out:

```graphql
{ issues(filter: { state: { type: { neq: "triage" } } }) { nodes { identifier title } } }
```

To accept one, give it another `stateId`. Only a key that belongs to a member can do that, or delete it.

## What a key may do

A key can do everything its owner can do with issues, or only what you choose when you make it. These are Linear's permissions:

| Permission | Allows |
|---|---|
| Read | every query |
| Write | every mutation, including deleting |
| Create and update issues | `issueCreate`, `issueUpdate`, adding and removing labels, attachments and links between issues, uploading images |
| Create comments | `commentCreate`, uploading images |

You can also limit a key to some teams. It then can't see or change issues in other teams, or tell that those teams exist. It does see all people, projects, labels and status names, but not which teams a project belongs to.

A key without Read gets back only what it needs to refer to what it made: ids, the identifier, the address, and what it sent itself.

Limited keys work with `/graphql`. With `/mcp` they need Read and all teams, and each tool then checks its own permission. They don't work with the rest of `/api`, apart from images. A key can never create other keys or change a password.

Every change is recorded as `Your Name (key name)`. A program that acts for other people can pass `createAsUser` when it creates something, and ptrack then shows `That Name (via key name)`. No person can have ` (via ` in their name, so such a name is never taken for a person. Somebody may still have one from an older version of ptrack. What they wrote before ptrack stored who writes something counts as written by a program, even after they are renamed. So does what you wrote back then with a key that is itself called something like `via Slack`. What you write with such a key now counts as yours, although its text looks like a program's.

A program that uses `ptrack mcp` has no key and writes under the name it gives itself. That counts as written by a program, even if a person has the same name. Only what such programs wrote with an older version of ptrack still counts as that person's.

## What there is

**Queries:** `viewer`, `organization`, `teams`, `team`, `users`, `user`, `workflowStates`, `workflowState`, `issueLabels`, `issueLabel`, `projects`, `project`, `issues`, `issue`, `searchIssues`, `issueRelation`, `comments`, `comment`, `attachments`, `attachment`, `attachmentsForURL`.

**Mutations:** `issueCreate`, `issueUpdate`, `issueDelete`, `issueAddLabel`, `issueRemoveLabel`, `issueLabelCreate`, `issueRelationCreate`, `issueRelationDelete`, `commentCreate`, `commentUpdate`, `commentDelete`, `attachmentCreate`, `attachmentUpdate`, `attachmentLinkURL`, `attachmentDelete`.

Any GraphQL explorer can list the fields, because the API describes itself.

Lists take `first`, `after`, `last`, `before`, `orderBy` and mostly `filter`, with the comparisons Linear has. A page has 50 items unless you ask for another number, up to 250.

## What is different

- **A request succeeds or fails as a whole.** If one mutation in it fails, none of them happen. Linear may keep the first ones.
- **`issueDelete` is permanent.** ptrack has no trash or archive.
- **Triage depends on who creates an issue.** Linear puts every issue without a `stateId` in triage if the team uses it. ptrack only does that with issues from people who aren't members, and then a `stateId` doesn't change it.
- **Statuses are shared by all teams.** Each team still shows them with ids of its own, as at Linear.
- **Some fields are always empty,** such as cycles, milestones, reactions and email addresses. They exist because Linear's SDK asks for them.
- **Not included:** webhooks, OAuth, file uploads through GraphQL, replies to comments, batch and archive mutations, moving an issue to another team, and changing teams, people, projects or statuses. Asking for one of these gives an error that names it.
- **There is no rate limit,** but a single request that would read too much is refused.

Issues and teams copied from Linear keep the ids they had there.

## Errors

Errors look like Linear's:

```json
{"data":null,"errors":[{"message":"Entity not found: Issue - Could not find referenced Issue \"PT-99\".","path":["issue"],"extensions":{"type":"invalid input","code":"INPUT_ERROR","userError":true,"userPresentableMessage":"…"}}]}
```

| Status | `code` | Meaning |
|---|---|---|
| 200 | `INPUT_ERROR` | something doesn't exist or isn't valid |
| 200 | `FORBIDDEN` | the key isn't allowed to do that |
| 400 | `GRAPHQL_PARSE_FAILED`, `GRAPHQL_VALIDATION_FAILED`, `BAD_REQUEST` | the request itself is wrong, and nothing was run |
| 401 | `AUTHENTICATION_ERROR` | the key is missing, wrong or revoked |
| 500 | `INTERNAL_SERVER_ERROR` | ptrack is in trouble; try again |

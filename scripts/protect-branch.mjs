import { execFileSync } from "node:child_process";

const API = "https://api.github.com";
const APPLY = process.argv.includes("--apply");
const TOKEN = process.env.GITHUB_TOKEN;

if (!TOKEN) {
  throw new Error("GITHUB_TOKEN environment variable is missing.");
}

// Detect repository from Git remote
const remote = execFileSync("git", ["remote", "get-url", "origin"], {
  encoding: "utf8",
}).trim();

const match = remote.match(/github\.com[:/]([^/]+)\/([^/]+?)(?:\.git)?$/);

if (!match) {
  throw new Error("Could not detect GitHub owner/repository from origin.");
}

const [, owner, repo] = match;
const headers = {
  Authorization: `Bearer ${TOKEN}`,
  Accept: "application/vnd.github+json",
  "X-GitHub-Api-Version": "2022-11-28",
  "Content-Type": "application/json",
};

async function request(path, options = {}) {
  const response = await fetch(`${API}${path}`, {
    ...options,
    headers: { ...headers, ...options.headers },
  });

  const body = await response.text();

  if (!response.ok) {
    throw new Error(`GitHub API ${response.status}: ${body}`);
  }

  return body ? JSON.parse(body) : null;
}

async function main() {
  console.log("\n=== GitHub Branch Protection ===\n");

  const repository = await request(`/repos/${owner}/${repo}`);

  const branch = repository.default_branch;
  const endpoint = `/repos/${owner}/${repo}/branches/${encodeURIComponent(branch)}/protection`;

  console.log(`Repository : ${owner}/${repo}`);
  console.log(`Branch     : ${branch}`);

  const policy = {
    required_status_checks: null,
    enforce_admins: true,
    required_pull_request_reviews: {
      dismiss_stale_reviews: true,
      require_code_owner_reviews: false,
      required_approving_review_count: 0,
    },
    restrictions: null,
    required_linear_history: true,
    allow_force_pushes: false,
    allow_deletions: false,
    required_conversation_resolution: true,
  };

  console.log("\nPolicy:");
  console.log("- Pull requests required");
  console.log("- Approvals required: 0");
  console.log("- Stale approvals dismissed");
  console.log("- Conversation resolution required");
  console.log("- Linear history required");
  console.log("- Force pushes disabled");
  console.log("- Branch deletion disabled");
  console.log("- Admin enforcement enabled");

  if (!APPLY) {
    console.log("\nPreview only. No changes made.");
    console.log("Run with --apply to enable protection.");
    return;
  }

  await request(endpoint, {
    method: "PUT",
    body: JSON.stringify(policy),
  });

  console.log("\nProtection applied. Verifying...");

  const result = await request(endpoint);

  console.log("\nVerification:");
  console.log({
    branch,
    protected: true,
    approvals:
      result.required_pull_request_reviews.required_approving_review_count,
    linearHistory: result.required_linear_history.enabled,
    forcePushes: result.allow_force_pushes.enabled,
    deletions: result.allow_deletions.enabled,
    conversationResolution: result.required_conversation_resolution.enabled,
  });

  console.log("\nSUCCESS: Branch protection configured.");
}

main().catch((error) => {
  console.error("\nFAILED:", error.message);
  process.exitCode = 1;
});

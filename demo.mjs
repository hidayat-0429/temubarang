
import { qodercliAuth, query } from "@qoder-ai/qoder-agent-sdk";

const q = query({
  prompt: "Jelaskan struktur folder dan fungsi file dalam project ini. Jangan mengubah file apa pun.",
  options: {
    auth: qodercliAuth(),
    cwd: process.cwd()
  }
});

try {
  for await (const message of q) {
    console.dir(message, { depth: null });
  }
} finally {
  await q.close();
}

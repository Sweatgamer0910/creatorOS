import { handle } from "@/lib/api/v1";
import { deleteAccount } from "@/lib/settings/actions";

// DELETE /api/v1/account -> 204
// Same as the website's Delete Account: revokes the Google token, then
// deletes the user, which cascades to the workspace, its content, every
// session (including this bearer token) and linked accounts.
export const DELETE = handle(async () => {
  await deleteAccount();
});

import { useMutation, useQueryClient } from '@tanstack/react-query';
import { authClient } from '@/core/http';

export function useLogoutMutation() {
  const queryClient = useQueryClient();

  const doLogout = () => {
    // Clear all cached data so UI doesn't show stale user data
    queryClient.clear();
    // Force full page navigation to login (bypass router state issues)
    window.location.href = '/login';
  };

  return useMutation({
    mutationFn: async () => {
      // Fire sign-out API in background with timeout — don't block UI
      const timeout = new Promise(resolve => setTimeout(resolve, 3000));
      const signOut = (async () => {
        try {
          await authClient.signOut();
        } catch {
          // ignore
        }
      })();
      await Promise.race([signOut, timeout]);
    },
    onSuccess: doLogout,
    onError: doLogout,
  });
}

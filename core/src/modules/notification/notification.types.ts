export type RegisterFcmTokenInput = {
  userId: string;
  token: string;
  platform: string;
};

export type PushMessage = {
  title: string;
  body: string;
  data?: Record<string, string>;
};

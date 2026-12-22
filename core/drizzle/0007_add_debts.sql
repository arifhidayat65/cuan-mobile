CREATE TABLE `debts` (
	`id` text PRIMARY KEY NOT NULL,
	`user_id` text NOT NULL,
	`type` text NOT NULL,
	`person_name` text NOT NULL,
	`amount` text NOT NULL,
	`paid_amount` text DEFAULT '0' NOT NULL,
	`description` text DEFAULT '' NOT NULL,
	`due_date` integer,
	`is_settled` integer DEFAULT false NOT NULL,
	`created_at` integer DEFAULT (cast(unixepoch('subsecond') * 1000 as integer)) NOT NULL,
	`updated_at` integer DEFAULT (cast(unixepoch('subsecond') * 1000 as integer)) NOT NULL,
	FOREIGN KEY (`user_id`) REFERENCES `user`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX `debts_user_id_idx` ON `debts` (`user_id`);

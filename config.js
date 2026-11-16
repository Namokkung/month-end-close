// Supabase connection for the month-end close app.
// Find these in Supabase: Project Settings → API.
// The anon (public) key is meant to be in browser code; access is protected by the
// row-level security policies in supabase/schema.sql. Never put the service_role key here.
window.APP_CONFIG = {
  supabaseUrl: "https://votqlxrznlkpttmfaovf.supabase.co",
  supabaseAnonKey: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZvdHFseHJ6bmxrcHR0bWZhb3ZmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQ4MzEyNjksImV4cCI6MjExMDQwNzI2OX0.M7NQJPVcMjWJZAxNUgE7xRgxp3jxLFNbe0nzH4WYq-Y",
  // usernames like hofacaa01 are stored as hofacaa01@<emailDomain> in Supabase Auth
  emailDomain: "fa-close.local"
};

# frozen_string_literal: true

# Step 1: Mount MCP middleware into the Rack stack (must happen before app.initialize!).
# Endpoints:
#   GET  /mcp/sse      — SSE stream (Claude Desktop, MCP Inspector)
#   POST /mcp/messages — JSON-RPC messages
FastMcp.mount_in_rails(
  Rails.application,
  name: "elactancia-mcp",
  version: "1.0.0",
  path_prefix: "/mcp"
)

# Step 2: Register tools after the app is fully initialized so Zeitwerk has autoloaded them.
Rails.application.config.after_initialize do
  FastMcp.server.register_tools(
    SearchProductTool,
    GetProductInfoTool,
    CheckBreastfeedingCompatibilityTool
  )
end

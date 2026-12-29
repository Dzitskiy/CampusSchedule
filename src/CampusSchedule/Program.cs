var builder = WebApplication.CreateBuilder(args);
// Load the optional ConfigMap before environment and command-line overrides.
builder.Configuration
    .AddJsonFile("config/appsettings.json", optional: true, reloadOnChange: false)
    .AddEnvironmentVariables()
    .AddCommandLine(args);

var app = builder.Build();
var version = app.Configuration["CAMPUS_VERSION"] ?? "1.0";
var site = app.Configuration["Campus:Site"];
var tokenPath = Path.Combine(app.Environment.ContentRootPath, "secrets", "api-token");
var tokenConfigured = !string.IsNullOrWhiteSpace(app.Configuration["CAMPUS_API_TOKEN"])
    || (File.Exists(tokenPath) && !string.IsNullOrWhiteSpace(File.ReadAllText(tokenPath)));

// Only expose the presence of the training token.
app.MapGet("/api/config", () => new { version, site, tokenConfigured });
var instance = Environment.MachineName;
var broken = version == "3.0";
if (broken)
    app.Logger.LogError("CampusSchedule 3.0: invalid room catalogue. /ready will return 503.");
app.UseDefaultFiles();
app.UseStaticFiles();
app.MapGet("/health", () => Results.Ok("alive"));
app.MapGet("/ready", IResult () => broken
    ? Results.Problem("Room catalogue unavailable", statusCode: 503)
    : Results.Ok("ready"));
app.MapGet("/api/info", () => new
{
    application = "CampusSchedule", version, instance, time = DateTimeOffset.UtcNow
});
app.MapGet("/api/schedule", () => new
{
    version, instance, site, tokenConfigured,
    lessons = new[] {
        new { time = "09:00", title = "Программирование", room = "Б-204" },
        new { time = "10:45", title = "Базы данных", room = "А-310" },
        new { time = "12:30", title = "Компьютерные сети", room = "В-115" },
        new { time = "14:15", title = "DevOps", room = "А-401" }
    }.Select(x => new { x.time, x.title, room = version == "2.0" ? x.room : null })
});
app.Run();

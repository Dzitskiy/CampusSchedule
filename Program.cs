var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();
var version = Environment.GetEnvironmentVariable("CAMPUS_VERSION") ?? "1.0";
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
    version, instance,
    lessons = new[] {
        new { time = "09:00", title = "Программирование", room = "Б-204" },
        new { time = "10:45", title = "Базы данных", room = "А-310" },
        new { time = "12:30", title = "Компьютерные сети", room = "В-115" },
        new { time = "14:15", title = "DevOps", room = "А-401" }
    }.Select(x => new { x.time, x.title, room = version == "2.0" ? x.room : null })
});
app.Run();

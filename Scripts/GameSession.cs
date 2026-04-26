using Godot;
using System;

public enum GameDifficulty
{
	Easy = 0,
	Medium = 1,
	Hard = 2
}

/// <summary>
/// État de session commun (HP/chrono/progression) partagé entre les modes.
/// Le score reste géré par ScoreManager (autoload séparé).
/// </summary>
public partial class GameSession : Node
{
	[Signal] public delegate void LivesChangedEventHandler(int lives, int maxLives);
	[Signal] public delegate void TimeChangedEventHandler(int timeLeftSeconds, int durationSeconds);
	[Signal] public delegate void RunEndedEventHandler(string reason); // "time_up" | "no_lives"
	[Signal] public delegate void ProgressionChangedEventHandler(int progression);

	public int MaxLives { get; private set; } = 3;
	public int Lives { get; private set; } = 3;

	public int DurationSeconds { get; private set; } = 180;
	public int TimeLeftSeconds { get; private set; } = 180;

	public int Progression { get; private set; } = 0;
	public GameDifficulty Difficulty { get; private set; } = GameDifficulty.Easy;

	// Paramètres simples qui scaleront avec la progression.
	public int GetMathTargetEquations()
	{
		return Difficulty switch
		{
			GameDifficulty.Easy => 5 + Math.Min(3, Progression / 2),
			GameDifficulty.Medium => 6 + Math.Min(4, Progression / 2),
			_ => 7 + Math.Min(5, Progression / 2),
		};
	}

	public int GetMathMaxValue()
	{
		return Difficulty switch
		{
			GameDifficulty.Easy => 20 + Math.Min(10, Progression * 2),
			GameDifficulty.Medium => 50 + Math.Min(20, Progression * 3),
			_ => 80 + Math.Min(40, Progression * 4),
		};
	}

	public int GetMathHoles()
	{
		return Difficulty switch
		{
			GameDifficulty.Easy => 5 + Math.Min(3, Progression / 2),
			GameDifficulty.Medium => 6 + Math.Min(4, Progression / 2),
			_ => 7 + Math.Min(5, Progression / 2),
		};
	}

	public int GetWordSearchWordCount()
	{
		return Difficulty switch
		{
			GameDifficulty.Easy => 6 + Math.Min(2, Progression / 3),
			GameDifficulty.Medium => 8 + Math.Min(3, Progression / 3),
			_ => 10 + Math.Min(4, Progression / 3),
		};
	}

	public bool IsRunning => _timer != null && !_timer.IsStopped();
	public int GetProgression() => Progression;
	public int GetDifficulty() => (int)Difficulty;
	public int GetTimeLeftSeconds() => TimeLeftSeconds;

	private Timer _timer;

	public override void _Ready()
	{
		_timer = new Timer
		{
			Name = "SessionTimer",
			WaitTime = 1.0,
			OneShot = false,
			Autostart = false,
			ProcessCallback = Timer.TimerProcessCallback.Idle
		};
		AddChild(_timer);
		_timer.Timeout += OnTimerTick;
	}

	public void StartRun(int durationSeconds = 180, int maxLives = 3, int startLives = 3, int progression = 0, int difficulty = 0)
	{
		DurationSeconds = Math.Max(1, durationSeconds);
		TimeLeftSeconds = DurationSeconds;

		MaxLives = Math.Max(1, maxLives);
		Lives = Math.Clamp(startLives, 0, MaxLives);

		Progression = Math.Max(0, progression);
		Difficulty = (GameDifficulty)Math.Clamp(difficulty, 0, 2);

		EmitSignal(SignalName.ProgressionChanged, Progression);
		EmitSignal(SignalName.LivesChanged, Lives, MaxLives);
		EmitSignal(SignalName.TimeChanged, TimeLeftSeconds, DurationSeconds);

		_timer?.Stop();
		_timer?.Start();
	}

	public void StopRun()
	{
		_timer?.Stop();
	}

	public void AddTime(int seconds)
	{
		TimeLeftSeconds = Math.Max(0, TimeLeftSeconds + seconds);
		EmitSignal(SignalName.TimeChanged, TimeLeftSeconds, DurationSeconds);
	}

	public void AddLife(int lives)
	{
		Lives = Math.Clamp(Lives + lives, 0, MaxLives);
		EmitSignal(SignalName.LivesChanged, Lives, MaxLives);
	}

	public void OnWrong()
	{
		if (!IsRunning) return;
		Lives = Math.Max(0, Lives - 1);
		EmitSignal(SignalName.LivesChanged, Lives, MaxLives);
		if (Lives <= 0)
		{
			EndRun("no_lives");
		}
	}

	public void OnPuzzleWon()
	{
		Progression += 1;
		// Bonus de temps pour chaque victoire (Gameplay HP dynamique)
		int bonusTime = Math.Max(10, 30 - (Progression * 2));
		AddTime(bonusTime);
		EmitSignal(SignalName.ProgressionChanged, Progression);
	}

	private void OnTimerTick()
	{
		if (TimeLeftSeconds <= 0)
			return;

		TimeLeftSeconds = Math.Max(0, TimeLeftSeconds - 1);
		EmitSignal(SignalName.TimeChanged, TimeLeftSeconds, DurationSeconds);
		if (TimeLeftSeconds <= 0)
		{
			EndRun("time_up");
		}
	}

	private void EndRun(string reason)
	{
		_timer?.Stop();
		EmitSignal(SignalName.RunEnded, reason);
	}
}

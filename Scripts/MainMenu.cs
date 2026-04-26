using Godot;
using System;

public partial class MainMenu : CanvasLayer
{
	private Button _btnMaths;
	private Button _btnWords;
	private Button _btnLeaderboard;
	private Button _btnSettings;
	private Button _btnExit;
	private Button _btnProfile;
	private Label _avatarLabel;
	private Label _nameLabel;
	private ColorRect _fadeOverlay;
	private GameSession _session;
	private Node _profileManager;

	public override void _Ready()
	{
		GD.Print("MainMenu._Ready() started");
		
		_session = GetNodeOrNull<GameSession>("/root/GameSession");
		_profileManager = GetNodeOrNull<Node>("/root/ProfileManager");

		// 1. Récupération des nœuds avec vérifications
		_btnMaths = GetNodeOrNull<Button>("MarginContainer/MainLayout/ButtonsLayout/MathBtn");
		_btnWords = GetNodeOrNull<Button>("MarginContainer/MainLayout/ButtonsLayout/WordBtn");
		_btnLeaderboard = GetNodeOrNull<Button>("MarginContainer/MainLayout/BottomBar/LeaderboardBtn");
		_btnSettings = GetNodeOrNull<Button>("MarginContainer/MainLayout/BottomBar/SettingsBtn");
		_btnExit = GetNodeOrNull<Button>("MarginContainer/MainLayout/BottomBar/ExitBtn");
		_btnProfile = GetNodeOrNull<Button>("MarginContainer/MainLayout/ProfileBar/ProfileBtn");
		_avatarLabel = GetNodeOrNull<Label>("MarginContainer/MainLayout/ProfileBar/ProfileInfo/AvatarLabel");
		_nameLabel = GetNodeOrNull<Label>("MarginContainer/MainLayout/ProfileBar/ProfileInfo/NameLabel");
		_fadeOverlay = GetNodeOrNull<ColorRect>("FadeOverlay");

		// Vérifier les nœuds critiques
		if (_btnMaths == null) GD.PrintErr("MathBtn not found!");
		if (_btnWords == null) GD.PrintErr("WordBtn not found!");
		if (_btnExit == null) GD.PrintErr("ExitBtn not found!");

		// 2. Afficher le profil actuel
		UpdateProfileDisplay();

		// 3. Connexion des signaux (avec vérifications)
		if (_btnMaths != null) _btnMaths.Pressed += OnMathsPressed;
		if (_btnWords != null) _btnWords.Pressed += OnWordsPressed;
		if (_btnLeaderboard != null) _btnLeaderboard.Pressed += OnLeaderboardPressed;
		if (_btnSettings != null) _btnSettings.Pressed += OnSettingsPressed;
		if (_btnExit != null) _btnExit.Pressed += OnExitPressed;
		if (_btnProfile != null) _btnProfile.Pressed += OnProfilePressed;

		// 4. Animation de fondu d'entrée
		if (_fadeOverlay != null)
		{
			_fadeOverlay.Show();
			_fadeOverlay.Modulate = new Color(1, 1, 1, 1);
			
			Tween fadeTween = CreateTween();
			fadeTween.TweenProperty(_fadeOverlay, "modulate:a", 0.0f, 0.8f);
			fadeTween.Finished += () => { if (_fadeOverlay != null) _fadeOverlay.Hide(); };
		}

		// Animation d'apparition séquentielle des boutons
		// On retarde le calcul du PivotOffset pour s'assurer que les conteneurs ont calculé la taille
		CallDeferred(MethodName.AnimateButtons);
		
		GD.Print("MainMenu._Ready() completed");
	}

	private void AnimateButtons()
	{
		float delay = 0.5f;
		foreach (Button btn in new Button[] { _btnMaths, _btnWords, _btnLeaderboard, _btnSettings, _btnExit })
		{
			if (btn == null) continue;
			
			btn.Modulate = new Color(1, 1, 1, 0);
			btn.Scale = new Vector2(0.8f, 0.8f);
			btn.PivotOffset = btn.Size / 2; // Maintenant la Size sera correcte
			
			Tween appearTween = CreateTween().SetParallel(true);
			
			// Utilisation de SetDelay() pour décaler l'animation correctement dans un Tween parallèle
			appearTween.TweenProperty(btn, "modulate:a", 1.0f, 0.5f).SetDelay(delay);
			appearTween.TweenProperty(btn, "scale", new Vector2(1.0f, 1.0f), 0.5f)
					   .SetTrans(Tween.TransitionType.Back)
					   .SetDelay(delay);
			
			delay += 0.15f;
		}
	}

	// --- LOGIQUE DES BOUTONS ---

	private void OnMathsPressed()
	{
		GD.Print("Lancement du puzzle Maths !");
		_session?.StartRun(durationSeconds: 180, maxLives: 3, startLives: 3, progression: 0, difficulty: 0);
		ChangeSceneWithFade("res://Scenes/MathLevel.tscn");
	}

	private void OnWordsPressed()
	{
		GD.Print("Lancement du puzzle Mots !");
		_session?.StartRun(durationSeconds: 180, maxLives: 3, startLives: 3, progression: 0, difficulty: 0);
		ChangeSceneWithFade("res://Scenes/WordLevel.tscn");
	}

	private void OnLeaderboardPressed()
	{
		GD.Print("Ouverture du classement !");
		ChangeSceneWithFade("res://Scenes/Leaderboard.tscn");
	}

	private void OnSettingsPressed()
	{
		GD.Print("Ouverture des paramètres !");
		ChangeSceneWithFade("res://Scenes/Settings.tscn");
	}

	private void OnExitPressed()
	{
		GD.Print("Fermeture du jeu !");
		GetTree().Quit();
	}

	private void OnProfilePressed()
	{
		GD.Print("Ouverture sélection de profil !");
		ChangeSceneWithFade("res://Scenes/ProfileSelection.tscn");
	}

	private void UpdateProfileDisplay()
	{
		if (_profileManager == null || _avatarLabel == null || _nameLabel == null)
		{
			GD.Print("UpdateProfileDisplay: Un des nodes est null");
			return;
		} // <-- CORRECTION: Accolade fermante ajoutée ici

		try // <-- CORRECTION: Bloc try ajouté ici
		{
			// Appeler les méthodes GDScript via Call()
			var currentProfile = _profileManager.Call("get_current_profile").AsGodotDictionary();
			
			if (currentProfile.Count > 0)
			{
				_avatarLabel.Text = currentProfile["avatar"].AsString();
				_nameLabel.Text = currentProfile["name"].AsString();
			}
			else
			{
				_avatarLabel.Text = "🎮";
				_nameLabel.Text = "Joueur";
			}
		}
		catch (Exception e)
		{
			GD.PrintErr($"Erreur dans UpdateProfileDisplay: {e.Message}");
			_avatarLabel.Text = "🎮";
			_nameLabel.Text = "Joueur";
		}
	}

	// --- SYSTÈME DE TRANSITION PROFESSIONNEL ---

	private void ChangeSceneWithFade(string scenePath)
	{
		// Vérification si le fichier existe pour éviter un crash
		if (!FileAccess.FileExists(scenePath))
		{
			GD.PrintErr($"ERREUR : La scène à l'emplacement {scenePath} est introuvable !");
			return;
		}

		// Vérifier si _fadeOverlay existe
		if (_fadeOverlay == null)
		{
			GD.Print("FadeOverlay non trouvé, changement de scène sans fondu");
			GetTree().ChangeSceneToFile(scenePath);
			return;
		}

		// On réactive le voile noir pour le fondu de sortie
		_fadeOverlay.Show();
		_fadeOverlay.Modulate = new Color(1, 1, 1, 0);

		Tween tween = CreateTween();
		tween.TweenProperty(_fadeOverlay, "modulate:a", 1.0f, 0.4f); // Transition rapide de 0.4s
		
		// Une fois l'écran noir, on change de scène
		tween.Finished += () => GetTree().ChangeSceneToFile(scenePath);
	}
}

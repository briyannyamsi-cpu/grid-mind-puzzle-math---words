using Godot;
using System.Threading.Tasks;

/// <summary>
/// Façade pub unique pour le projet.
/// Remplacer les méthodes internes par les appels SDK (AdMob/Unity Ads) plus tard.
/// </summary>
public partial class AdsManager : Node
{
	[Signal] public delegate void RewardedResultEventHandler(bool rewarded, string placement);
	[Signal] public delegate void InterstitialClosedEventHandler(string placement);

	[Export] public bool SimulateAdsInEditor = true;

	public bool CanShowRewarded()
	{
		if (Engine.IsEditorHint() && SimulateAdsInEditor)
			return true;
		// TODO SDK: vérifier disponibilité rewarded
		return true;
	}

	public async void ShowRewarded(string placement = "revive")
	{
		// TODO SDK: remplacer par l'appel réel à la rewarded ad.
		await Task.Delay(250);
		bool rewarded = true;
		EmitSignal(SignalName.RewardedResult, rewarded, placement);
	}

	public async void ShowInterstitial(string placement = "between_levels")
	{
		// TODO SDK: remplacer par l'appel réel à l'interstitiel.
		await Task.Delay(150);
		EmitSignal(SignalName.InterstitialClosed, placement);
	}
}


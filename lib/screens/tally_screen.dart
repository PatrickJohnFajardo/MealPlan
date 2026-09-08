import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../services/tally_service.dart';
import '../widgets/vote_button.dart';

/// Admin screen for triggering the daily vote tally.
///
/// This screen fetches all votes for today, tallies them using the pure Dart
/// [TallyService], and saves the winning combo to Firestore. In production,
/// this logic should run as a scheduled Cloud Function instead.
///
/// Access: Navigate here via a long-press or hidden gesture on the main screen.
class TallyScreen extends ConsumerStatefulWidget {
  const TallyScreen({super.key});

  @override
  ConsumerState<TallyScreen> createState() => _TallyScreenState();
}

class _TallyScreenState extends ConsumerState<TallyScreen> {
  bool _isProcessing = false;
  TallyResult? _result;
  String? _error;
  bool _saved = false;

  Future<void> _runTally() async {
    setState(() {
      _isProcessing = true;
      _result = null;
      _error = null;
      _saved = false;
    });

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final tallyService = ref.read(tallyServiceProvider);

      final today = firestoreService.todayString;
      final votes = await firestoreService.getVotesForDate(today);

      final result = tallyService.tallyVotes(votes);

      if (result == null) {
        setState(() {
          _error = 'No selections found for today ($today).';
          _isProcessing = false;
        });
        return;
      }

      setState(() {
        _result = result;
        _isProcessing = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Tally failed: $e';
        _isProcessing = false;
      });
    }
  }

  Future<void> _saveWinner() async {
    if (_result == null) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.saveWinningMeal(
        mainDish: _result!.winningMain,
        sideDish: _result!.winningSide,
      );

      setState(() {
        _saved = true;
        _isProcessing = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to save winner: $e';
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'TALLY',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 4.0,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Spacer(flex: 2),

              if (_isProcessing)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 1.5,
                  ),
                ),

              if (_error != null) ...[
                const Text(
                  'ERROR',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4.0,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 13,
                    height: 1.6,
                  ),
                ),
              ],

              if (_result != null && !_isProcessing) ...[
                const Text(
                  'RESULTS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4.0,
                  ),
                ),
                const SizedBox(height: 32),

                _resultRow('TOTAL SELECTIONS', '${_result!.totalVotes}'),
                const SizedBox(height: 16),
                _resultRow(
                  'WINNING MAIN',
                  '${_result!.winningMain} (${_result!.mainVoteCount})',
                ),
                const SizedBox(height: 8),
                _resultRow(
                  'WINNING SIDE',
                  '${_result!.winningSide} (${_result!.sideVoteCount})',
                ),

                if (_saved) ...[
                  const SizedBox(height: 32),
                  const Text(
                    'SAVED TO FIREBASE',
                    style: TextStyle(
                      color: Colors.white38,
                      fontSize: 12,
                      letterSpacing: 3.0,
                    ),
                  ),
                ],
              ],

              const Spacer(flex: 3),

              // Buttons
              if (!_isProcessing && _result == null && _error == null)
                VoteButton(label: 'Run Tally', onPressed: _runTally),

              if (!_isProcessing && _result != null && !_saved)
                Row(
                  children: [
                    Expanded(
                      child: VoteButton(
                        label: 'Rerun',
                        onPressed: _runTally,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: VoteButton(
                        label: 'Save Winner',
                        onPressed: _saveWinner,
                      ),
                    ),
                  ],
                ),

              if (!_isProcessing && _error != null)
                VoteButton(label: 'Retry', onPressed: _runTally),

              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 13,
            letterSpacing: 1.5,
          ),
        ),
        Flexible(
          child: Text(
            value.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

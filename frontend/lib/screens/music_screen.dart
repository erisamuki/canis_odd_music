import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/music.dart';
import '../services/api_service.dart';
import '../widgets/public_bottom_navigation_bar.dart';
import '../widgets/site_background.dart';
import 'booking_screen.dart';
import 'donation_screen.dart';

class MusicScreen extends StatefulWidget {
  const MusicScreen({
    super.key,
    this.initialMusicFuture,
    this.initialPurchaseMusicId,
  });

  final Future<List<Music>>? initialMusicFuture;
  final int? initialPurchaseMusicId;

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();

  late Future<List<Music>> musicFuture;

  int? currentTrackId;
  String? currentTrackTitle;
  bool loadingTrack = false;
  int? purchasingTrackId;
  bool _initialPurchaseScheduled = false;

  @override
  void initState() {
    super.initState();

    musicFuture = widget.initialMusicFuture ?? ApiService.getMusic();

    // When a song finishes, reset the selected track.
    _audioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;

      if (state.processingState == ProcessingState.completed) {
        setState(() {
          currentTrackId = null;
          loadingTrack = false;
        });
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> loadMusic() async {
    setState(() {
      musicFuture = ApiService.getMusic();
    });
  }

  Future<void> playMusic(Music music) async {
    try {
      setState(() {
        loadingTrack = true;
        currentTrackId = music.id;
        currentTrackTitle = music.title;
      });

      final url = ApiService.getFileUrl(music.audioUrl);

      // Stop the previous song completely.
      await _audioPlayer.stop();

      // Remove the previous audio source and load the new one.
      await _audioPlayer.setUrl(url);

      // Always start the newly selected song from the beginning.
      await _audioPlayer.seek(Duration.zero);

      // play() completes when playback stops, so don't keep the controls
      // disabled while the track is playing.
      final playback = _audioPlayer.play();
      if (mounted) {
        setState(() {
          loadingTrack = false;
        });
      }
      await playback;
    } catch (error) {
      if (!mounted) return;

      setState(() {
        currentTrackId = null;
        currentTrackTitle = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to play ${music.title}: $error',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          loadingTrack = false;
        });
      }
    }
  }

  Future<void> toggleMusic(Music music) async {
    // Different song selected.
    if (currentTrackId != music.id) {
      await playMusic(music);
      return;
    }

    // Same song selected.
    if (_audioPlayer.playing) {
      await _audioPlayer.pause();
    } else {
      await _audioPlayer.play();
    }

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> purchaseMusic(Music music) async {
    final details = await showDialog<_MobileMoneyDetails>(
      context: context,
      builder: (_) => _MobileMoneyPurchaseDialog(music: music),
    );
    if (details == null || !mounted) return;

    setState(() {
      purchasingTrackId = music.id;
    });

    try {
      final payment = await ApiService.createMusicPayment(
        musicId: music.id,
        network: details.network,
        phone: details.phone,
      );
      final reference = payment['reference'];
      if (reference is! String) {
        throw const FormatException('Invalid payment response');
      }

      if (!mounted) return;
      final downloadKey = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PaymentStatusDialog(reference: reference),
      );
      if (downloadKey == null || !mounted) return;

      final download = await ApiService.getDownload(downloadKey);
      final downloadUrl = download['downloadUrl'];
      if (downloadUrl is! String || downloadUrl.isEmpty) {
        throw const FormatException('Invalid download response');
      }

      final downloadUri = Uri.parse(ApiService.getFileUrl(downloadUrl));
      final openedDownload = await launchUrl(
        downloadUri,
        mode: LaunchMode.externalApplication,
      );
      if (!openedDownload) {
        throw Exception('Could not open the purchased download');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment confirmed. Download opened.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to complete purchase: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          purchasingTrackId = null;
        });
      }
    }
  }

  void _navigateToSection(PublicSection section) {
    switch (section) {
      case PublicSection.home:
        Navigator.popUntil(context, (route) => route.isFirst);
        return;
      case PublicSection.music:
        return;
      case PublicSection.booking:
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const BookingScreen()),
          (route) => route.isFirst,
        );
        return;
      case PublicSection.support:
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const DonationScreen()),
          (route) => route.isFirst,
        );
        return;
    }
  }

  Widget _buildMiniPlayer() {
    return SafeArea(
      top: false,
      child: Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: Color(0xF00A0A0A),
          border: Border(top: BorderSide(color: Colors.white24)),
        ),
        child: StreamBuilder<Duration>(
          stream: _audioPlayer.positionStream,
          builder: (context, positionSnapshot) {
            return StreamBuilder<Duration?>(
              stream: _audioPlayer.durationStream,
              builder: (context, durationSnapshot) {
                final position = positionSnapshot.data ?? Duration.zero;
                final duration = durationSnapshot.data ?? Duration.zero;
                final max = duration.inMilliseconds.toDouble();
                final value = position.inMilliseconds
                    .clamp(0, max > 0 ? max : 1)
                    .toDouble();

                return Row(
                  children: [
                    IconButton(
                      tooltip: _audioPlayer.playing ? 'Pause' : 'Play',
                      onPressed: () {
                        if (_audioPlayer.playing) {
                          _audioPlayer.pause();
                        } else {
                          _audioPlayer.play();
                        }
                      },
                      icon: Icon(
                        _audioPlayer.playing
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_fill,
                        color: const Color(0xFFD9A441),
                        size: 38,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentTrackTitle ?? 'Playing',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: max > 0 ? value / max : 0,
                            backgroundColor: Colors.white24,
                            color: const Color(0xFFD9A441),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${_formatMiniDuration(position)} / ${_formatMiniDuration(duration)}',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  String _formatMiniDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString();
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CANIS ODD MUSIC',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (isWide) ...[
            TextButton(
              onPressed: () =>
                  Navigator.popUntil(context, (route) => route.isFirst),
              child: const Text('Home'),
            ),
            TextButton(
              onPressed: null,
              child: const Text(
                'Music',
                style: TextStyle(
                  color: Color(0xFFD9A441),
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BookingScreen()),
              ),
              child: const Text('Booking'),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DonationScreen()),
              ),
              child: const Text('Support'),
            ),
          ],
          IconButton(
            onPressed: loadMusic,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: currentTrackId == null && isWide
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (currentTrackId != null) _buildMiniPlayer(),
                if (!isWide)
                  PublicBottomNavigationBar(
                    currentSection: PublicSection.music,
                    onDestinationSelected: _navigateToSection,
                  ),
              ],
            ),
      body: SiteBackground(
        child: FutureBuilder<List<Music>>(
          future: musicFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Unable to load music',
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: loadMusic,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            final music = snapshot.data ?? [];

            if (music.isEmpty) {
              return const Center(
                child: Text(
                  'No music available',
                  style: TextStyle(color: Colors.white),
                ),
              );
            }

            final initialPurchaseMusicId = widget.initialPurchaseMusicId;
            if (initialPurchaseMusicId != null && !_initialPurchaseScheduled) {
              _initialPurchaseScheduled = true;
              Music? trackToPurchase;
              for (final track in music) {
                if (track.id == initialPurchaseMusicId) {
                  trackToPurchase = track;
                  break;
                }
              }
              if (trackToPurchase != null) {
                final selectedTrack = trackToPurchase;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) unawaited(purchaseMusic(selectedTrack));
                });
              }
            }

            // Listen to AudioPlayer state changes so the UI
            // always knows whether the current song is playing.
            return StreamBuilder<PlayerState>(
              stream: _audioPlayer.playerStateStream,
              builder: (context, playerSnapshot) {
                final playerState = playerSnapshot.data;

                final isPlaying = playerState?.playing ?? false;

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 20,
                  ),
                  itemCount: music.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xE51A1A1A),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: const Text(
                              'Free preview: stream any track below. '
                              'Downloads cost 700 UGX and use MTN or Airtel Mobile Money.',
                              style:
                                  TextStyle(color: Colors.white, height: 1.5),
                            ),
                          ),
                        ),
                      );
                    }

                    final track = music[index - 1];

                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: _MusicCard(
                          music: track,
                          isCurrentTrack: currentTrackId == track.id,
                          isPlaying: currentTrackId == track.id && isPlaying,
                          isLoading: loadingTrack && currentTrackId == track.id,
                          isPurchasing: purchasingTrackId == track.id,
                          onPlay: () => toggleMusic(track),
                          onBuyDownload: () => purchaseMusic(track),
                          audioPlayer: _audioPlayer,
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _MusicCard extends StatelessWidget {
  final Music music;
  final bool isCurrentTrack;
  final bool isPlaying;
  final bool isLoading;
  final bool isPurchasing;
  final VoidCallback onPlay;
  final VoidCallback onBuyDownload;
  final AudioPlayer audioPlayer;

  const _MusicCard({
    required this.music,
    required this.isCurrentTrack,
    required this.isPlaying,
    required this.isLoading,
    required this.isPurchasing,
    required this.onPlay,
    required this.onBuyDownload,
    required this.audioPlayer,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 400;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: EdgeInsets.all(isCompact ? 12 : 16),
        child: Column(
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: isCompact ? 64 : 72,
                    height: isCompact ? 64 : 72,
                    child: music.coverImage == null || music.coverImage!.isEmpty
                        ? const ColoredBox(
                            color: Color(0xFF32230D),
                            child: Image(
                              image: AssetImage(
                                'assets/images/_MG_4462_mobile.jpg',
                              ),
                              fit: BoxFit.cover,
                            ),
                          )
                        : Image.network(
                            ApiService.getFileUrl(music.coverImage!),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const ColoredBox(
                              color: Color(0xFF32230D),
                              child: Image(
                                image: AssetImage(
                                  'assets/images/_MG_4462_mobile.jpg',
                                ),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                  ),
                ),
                SizedBox(width: isCompact ? 12 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        music.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        music.artist ?? 'Unknown artist',
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Free preview',
                        style: TextStyle(
                          color: Color(0xFFD9A441),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  iconSize: 48,
                  onPressed: isLoading ? null : onPlay,
                  icon: isLoading
                      ? const SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(),
                        )
                      : Icon(
                          isPlaying ? Icons.pause_circle : Icons.play_circle,
                        ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: isPurchasing ? null : onBuyDownload,
                icon: isPurchasing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined),
                label: Text(
                  isPurchasing
                      ? 'STARTING PAYMENT...'
                      : '${isCompact ? 'DOWNLOAD' : 'BUY DOWNLOAD'} - ${music.price} UGX',
                ),
              ),
            ),
            if (isCurrentTrack) ...[
              const SizedBox(height: 12),
              StreamBuilder<Duration>(
                stream: audioPlayer.positionStream,
                builder: (context, positionSnapshot) {
                  final position = positionSnapshot.data ?? Duration.zero;

                  return StreamBuilder<Duration?>(
                    stream: audioPlayer.durationStream,
                    builder: (context, durationSnapshot) {
                      final duration = durationSnapshot.data ?? Duration.zero;

                      final max = duration.inMilliseconds.toDouble();

                      final value = position.inMilliseconds
                          .clamp(
                            0,
                            max > 0 ? max : 1,
                          )
                          .toDouble();

                      return Column(
                        children: [
                          Slider(
                            min: 0,
                            max: max > 0 ? max : 1,
                            value: value,
                            onChanged: max > 0
                                ? (newValue) {
                                    audioPlayer.seek(
                                      Duration(
                                        milliseconds: newValue.round(),
                                      ),
                                    );
                                  }
                                : null,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatDuration(position),
                              ),
                              Text(
                                _formatDuration(duration),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');

    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');

    return '$minutes:$seconds';
  }
}

class _MobileMoneyDetails {
  const _MobileMoneyDetails({
    required this.network,
    required this.phone,
  });

  final String network;
  final String phone;
}

class _MobileMoneyPurchaseDialog extends StatefulWidget {
  const _MobileMoneyPurchaseDialog({required this.music});

  final Music music;

  @override
  State<_MobileMoneyPurchaseDialog> createState() =>
      _MobileMoneyPurchaseDialogState();
}

class _MobileMoneyPurchaseDialogState
    extends State<_MobileMoneyPurchaseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  String _network = 'MTN';

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(
      context,
      _MobileMoneyDetails(
        network: _network,
        phone: _phoneController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Buy ${widget.music.title}'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.music.price} UGX',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _network,
                decoration: const InputDecoration(
                  labelText: 'Mobile money network',
                ),
                items: const [
                  DropdownMenuItem(value: 'MTN', child: Text('MTN')),
                  DropdownMenuItem(value: 'AIRTEL', child: Text('Airtel')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _network = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Mobile money number',
                  hintText: 'e.g. 077... or +256 77...',
                ),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                  final nationalNumber = digits.startsWith('256')
                      ? digits.substring(3)
                      : digits.startsWith('0')
                          ? digits.substring(1)
                          : digits;
                  if (!RegExp(r'^7\d{8}$').hasMatch(nationalNumber)) {
                    return 'Enter a valid Uganda mobile number';
                  }
                  return null;
                },
              ),
              const Text(
                'Approve the payment in the mobile-money prompt. Never enter '
                'your PIN in this app.',
                style: TextStyle(color: Colors.white70, height: 1.4),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('CONTINUE TO PAYMENT'),
        ),
      ],
    );
  }
}

class _PaymentStatusDialog extends StatefulWidget {
  const _PaymentStatusDialog({required this.reference});

  final String reference;

  @override
  State<_PaymentStatusDialog> createState() => _PaymentStatusDialogState();
}

class _PaymentStatusDialogState extends State<_PaymentStatusDialog> {
  Timer? _pollTimer;
  bool _checking = false;
  String _status = 'PENDING';
  String? _downloadKey;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _checkPaymentStatus(),
    );
    _checkPaymentStatus();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkPaymentStatus() async {
    if (_checking || _downloadKey != null || _status == 'FAILED') return;

    setState(() {
      _checking = true;
      _errorMessage = null;
    });

    try {
      final response = await ApiService.getMusicPaymentStatus(widget.reference);
      final data = response['data'];
      if (data is! Map ||
          data['status'] is! String ||
          (data['downloadKey'] != null && data['downloadKey'] is! String)) {
        throw const FormatException('Invalid payment status response');
      }

      if (!mounted) return;
      setState(() {
        _status = data['status'] as String;
        _downloadKey = data['downloadKey'] as String?;
      });
      if (_downloadKey != null || _status == 'FAILED') {
        _pollTimer?.cancel();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not check payment status: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isComplete = _downloadKey != null;
    final isFailed = _status == 'FAILED';

    return AlertDialog(
      title: Text(
        isComplete
            ? 'Payment confirmed'
            : isFailed
                ? 'Payment not completed'
                : 'Waiting for payment',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isComplete && !isFailed)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Center(child: CircularProgressIndicator()),
            ),
          Text(
            isComplete
                ? 'Your payment is verified. Continue to your download.'
                : isFailed
                    ? 'The payment was not completed. Close this message to try again.'
                    : 'Approve the prompt on your phone. We are checking for confirmation.',
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isComplete ? 'CLOSE' : 'CHECK LATER'),
        ),
        if (isComplete)
          FilledButton(
            onPressed: () => Navigator.pop(context, _downloadKey),
            child: const Text('GET DOWNLOAD'),
          )
        else if (!isFailed)
          TextButton(
            onPressed: _checking ? null : _checkPaymentStatus,
            child: const Text('CHECK NOW'),
          ),
      ],
    );
  }
}

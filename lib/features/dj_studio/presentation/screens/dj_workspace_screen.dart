import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../domain/entities/deck_id.dart';
import '../bloc/dj_meters_cubit.dart';
import '../bloc/dj_studio_bloc.dart';
import '../bloc/dj_studio_event.dart';
import '../bloc/dj_studio_state.dart';
import '../widgets/crossfader_panel.dart';
import '../widgets/deck_meter.dart';
import '../widgets/deck_panel.dart';
import '../widgets/master_meter.dart';
import '../widgets/sfx_panel.dart';

/// The full-screen DJ workspace: two decks and a crossfader, landscape
/// only. It is a route of its own (outside the bottom-nav shell) so the
/// whole screen is the workspace, and so the orientation lock lives and
/// dies with the route - no tab-visibility tricks.
class DjWorkspaceScreen extends StatefulWidget {
  const DjWorkspaceScreen({super.key});

  @override
  State<DjWorkspaceScreen> createState() => _DjWorkspaceScreenState();
}

class _DjWorkspaceScreenState extends State<DjWorkspaceScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
  }

  @override
  void dispose() {
    // Back to the app's normal behavior (all orientations allowed).
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<DjStudioBloc>(
          create: (_) => getIt<DjStudioBloc>()..add(const DjStudioStarted()),
        ),
        BlocProvider<DjMetersCubit>(
          create: (_) => getIt<DjMetersCubit>(),
        ),
      ],
      child: const _WorkspaceView(),
    );
  }
}

class _WorkspaceView extends StatelessWidget {
  const _WorkspaceView();

  @override
  Widget build(BuildContext context) {
    return BlocListener<DjStudioBloc, DjStudioState>(
      listenWhen: (DjStudioState previous, DjStudioState current) =>
          current.failure != null && current.failure != previous.failure,
      listener: (BuildContext context, DjStudioState state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.failure!.message)),
        );
        context.read<DjStudioBloc>().add(const DjFailureAcknowledged());
      },
      child: Scaffold(
        appBar: AppBar(toolbarHeight: 44, title: const Text('DJ Studio')),
        body: SafeArea(
          child: BlocBuilder<DjStudioBloc, DjStudioState>(
            buildWhen: (DjStudioState previous, DjStudioState current) =>
                previous.isEngineAvailable != current.isEngineAvailable,
            builder: (BuildContext context, DjStudioState state) {
              if (!state.isEngineAvailable) {
                return const _EngineUnavailableView();
              }
              return const Padding(
                padding: EdgeInsets.all(AppConstants.spacingSm),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      flex: 4,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          DeckMeter(deck: DeckId.a),
                          SizedBox(width: 4),
                          Expanded(child: DeckPanel(deck: DeckId.a)),
                        ],
                      ),
                    ),
                    SizedBox(width: AppConstants.spacingSm),
                    Expanded(
                      flex: 3,
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              MasterMeter(),
                              SizedBox(height: 4),
                              CrossfaderPanel(),
                              SizedBox(height: AppConstants.spacingSm),
                              SfxPanel(),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: AppConstants.spacingSm),
                    Expanded(
                      flex: 4,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(child: DeckPanel(deck: DeckId.b)),
                          SizedBox(width: 4),
                          DeckMeter(deck: DeckId.b),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EngineUnavailableView extends StatelessWidget {
  const _EngineUnavailableView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(AppConstants.spacingLg),
        child: Text(
          'The DJ engine is available on Android only for now.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

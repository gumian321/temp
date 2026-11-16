"""Reporting guards: do not claim speedups from altered quotas or lighter loads."""
import argparse
import unittest

from run_battle_replay import configure_lane_environment, environment_assignment, feature_environment
from run_stress_lab import load_retained, summarize


def result(mode, frames=100, mean_ms=20, parts=25, actors=300, nav=1200):
    return {'mode': mode, 'report': {
        'frame': {'frames': frames, 'mean_ms': mean_ms, 'p95_ms': mean_ms * 1.5, 'p99_ms': mean_ms * 2},
        'draw_calls': {'mean': 150}, 'counts': {'parts': parts, 'actors': actors},
        'combat_phase_mean_ms': {'enemy_ai': 8}, 'main_phase_mean_ms': {'combat': 12},
        'diagnostic_work_budgets': {'enabled': False, 'nav_prepare_wall_usec': nav, 'spawn_prewarm_cells_per_call': 0},
    }}


class ReportingGuards(unittest.TestCase):
    def test_elapsed_weighting_does_not_average_fps(self):
        comparison = {'results': [result('legacy', 100, 10), result('legacy', 10, 100),
                                  result('optimized', 100, 10), result('optimized', 10, 100)]}
        report = summarize(comparison)
        self.assertAlmostEqual(report['lanes']['optimized']['rendered_fps'], 55)
        self.assertAlmostEqual(report['lanes']['optimized']['mean_ms'], 2000 / 110)
        self.assertTrue(report['repeat_noise_warning'])
        self.assertIsNone(report['acceptance'])

    def test_single_pair_cannot_establish_repeatability(self):
        report = summarize({'results': [result('legacy'), result('optimized', mean_ms=15)]})
        self.assertTrue(report['repeat_noise_warning'])

    def test_background_load_target_is_a_25ms_budget(self):
        report = summarize({'results': [result('legacy'), result('optimized', mean_ms=24)]}, target_fps=40)
        self.assertEqual(report['target_frame_ms'], 25)
        self.assertTrue(report['candidate_within_target_mean'])
        self.assertFalse(report['candidate_under_20ms_mean'])
        self.assertIsNone(report['acceptance'])

    def test_altered_work_budget_is_not_normal_performance(self):
        report = summarize({'results': [result('legacy'), result('optimized', nav=2**31-1)]})
        self.assertTrue(report['lanes']['legacy']['normal_work_budgets'])
        self.assertFalse(report['lanes']['optimized']['normal_work_budgets'])

    def test_module_loss_excludes_a_lighter_native_replay(self):
        expected = {'captured_player_parts': 25, 'captured_actors': 300}
        self.assertFalse(load_retained(expected, {'results': [result('legacy'), result('optimized', parts=2)]}))
        self.assertFalse(load_retained(expected, {'results': [result('legacy'), result('optimized', actors=100)]}))
        self.assertTrue(load_retained(expected, {'results': [result('legacy'), result('optimized')]}))
        recovered = result('optimized')
        recovered['report']['sampled_population'] = {'parts_min': 2, 'actors_min': 300}
        self.assertFalse(load_retained(expected, {'results': [result('legacy'), recovered]}))

    def test_production_does_not_enable_inherited_experiments(self):
        enabled = feature_environment(True, [], [])
        self.assertEqual(enabled, {})
        lane = configure_lane_environment({'RBPEW_ENABLE_NATIVE_CAVE_SWEEP': '1'}, 'optimized', enabled, [], {'legacy': {}, 'optimized': {}})
        self.assertNotIn('RBPEW_ENABLE_NATIVE_CAVE_SWEEP', lane)
        lane = configure_lane_environment({'RBPEW_ENABLE_CLEAR_POINT_RING': '1', 'RBPEW_ENABLE_NATIVE_EDGE_PACK': '1'}, 'optimized', enabled, [], {'legacy': {}, 'optimized': {}})
        self.assertNotIn('RBPEW_ENABLE_CLEAR_POINT_RING', lane)
        self.assertNotIn('RBPEW_ENABLE_NATIVE_EDGE_PACK', lane)

    def test_lane_override_is_literal_and_namespaced(self):
        self.assertEqual(environment_assignment('RBPEW_FAR_MOTION_PERIOD=3'), ('RBPEW_FAR_MOTION_PERIOD', '3'))
        for value in ['PATH=bad', 'RBPEW_BAD=one\ntwo', 'RBPEW-no=1']:
            with self.assertRaises(argparse.ArgumentTypeError):
                environment_assignment(value)


if __name__ == '__main__':
    unittest.main()

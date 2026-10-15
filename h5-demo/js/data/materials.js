/**
 * 《密信·1958》H5 —— 材质表
 *
 * 每种材质定义质量、弹性、摩擦、耐久与得分。
 * 质量 = 面积 × density（像素单位下的相对质量，便于统一调参）。
 *
 * 伤害公式（见 Simulation.applyImpact）：
 *   damage = max(0, 撞击法向速度 - threshold) × damageScale × min(2.5, 对方质量 / 自身质量)
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};

    var MATERIALS = {
        // 玻璃：脆、轻、一碰就碎
        glass: {
            id: 'glass',
            label: { zh: '玻璃', en: 'Glass' },
            density: 0.00040,
            restitution: 0.10,
            friction: 0.35,
            hp: 260,
            threshold: 90,
            damageScale: 0.50,
            score: 60,
            destructible: true
        },
        // 木板：中等强度，常见承重结构；低耐久 + 低阈值，直接命中应能打断、坍塌余波也应能压断
        wood: {
            id: 'wood',
            label: { zh: '木板', en: 'Wood' },
            density: 0.00060,
            restitution: 0.16,
            friction: 0.62,
            hp: 400,
            threshold: 100,
            damageScale: 0.30,
            score: 90,
            destructible: true
        },
        // 石头：沉重坚硬，难以直接击碎
        stone: {
            id: 'stone',
            label: { zh: '石头', en: 'Stone' },
            density: 0.00110,
            restitution: 0.06,
            friction: 0.78,
            hp: 1500,
            threshold: 240,
            damageScale: 0.16,
            score: 140,
            destructible: true
        },
        // 钢材：不可摧毁，用作地形与机关；密度对齐现实钢木比（≈13×），否则钢板会被一发掀翻
        steel: {
            id: 'steel',
            label: { zh: '钢材', en: 'Steel' },
            density: 0.00780,
            restitution: 0.05,
            friction: 0.55,
            hp: Infinity,
            threshold: Infinity,
            damageScale: 0,
            score: 0,
            destructible: false
        },
        // 目标物：特殊颜色的圆形/方形靶标
        target: {
            id: 'target',
            label: { zh: '目标物', en: 'Target' },
            density: 0.00050,
            restitution: 0.26,
            friction: 0.52,
            hp: 340,
            threshold: 80,
            damageScale: 0.38,
            score: 500,
            destructible: true
        },
        // 投掷物：科大校徽；减重（0.0075 → 0.0050）让远投命中木结构的手感更利落，仍重于木件、远轻于钢板
        projectile: {
            id: 'projectile',
            label: { zh: '校徽', en: 'Emblem' },
            density: 0.00500,
            restitution: 0.34,
            friction: 0.50,
            hp: Infinity,
            threshold: Infinity,
            damageScale: 0,
            score: 0,
            destructible: false
        }
    };

    /** 计算形状面积 */
    function areaOf(shape) {
        if (shape.shape === 'circle') return Math.PI * shape.r * shape.r;
        return shape.w * shape.h;
    }

    /** 由材质与几何尺寸计算质量 */
    function massOf(materialId, shape) {
        var mat = MATERIALS[materialId] || MATERIALS.wood;
        return Math.max(0.05, areaOf(shape) * mat.density);
    }

    /**
     * 计算一次碰撞对受击方造成的伤害。
     * @param {number} attackerMass 撞击方质量
     * @param {number} defenderMass 受击方质量
     * @param {string} defenderMaterialId 受击方材质
     * @param {number} impactSpeed 碰撞法向相对速度（像素/秒）
     */
    function damageOf(attackerMass, defenderMass, defenderMaterialId, impactSpeed) {
        var mat = MATERIALS[defenderMaterialId];
        if (!mat || !mat.destructible) return 0;
        var over = impactSpeed - mat.threshold;
        if (over <= 0) return 0;
        var massFactor = Math.min(2.5, attackerMass / Math.max(0.05, defenderMass));
        return over * mat.damageScale * massFactor;
    }

    NS.Materials = {
        list: MATERIALS,
        get: function (id) { return MATERIALS[id] || MATERIALS.wood; },
        areaOf: areaOf,
        massOf: massOf,
        damageOf: damageOf,
        ids: Object.keys(MATERIALS)
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);

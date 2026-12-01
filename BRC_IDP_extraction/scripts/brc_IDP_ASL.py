#!/bin/env python
# Last update: 27/11/2026
#
# ASL (perfusion) IDPs from the oxford_asl region analysis tables written by the BRC perfusion pipeline
# (analysis/aslMRI/processed/data/region_analysis/*.csv).
#
# Usage:
#   brc_IDP_ASL.py <subject dir>        print the IDP values (space separated, NaN when not available)
#   brc_IDP_ASL.py --list               print the IDP_list.txt entries (columns 2-5) for these IDPs
#
# The IDPs are defined once in IDPS below, so the values and the IDP_list.txt entries are always in the same order.
#
# Copyright 2026 University of Nottingham

import csv
import math
import os
import re
import sys

ASL_FOLDER = os.path.join("analysis", "aslMRI")
REGION_FOLDER = os.path.join(ASL_FOLDER, "processed", "data", "region_analysis")
ARRIVAL_IMAGE = os.path.join(ASL_FOLDER, "processed", "data", "aslMRI_arrival")   # only saved for multi-delay data
PVC_FOLDER = os.path.join(ASL_FOLDER, "preproc", "oxford_asl", "native_space", "pvcorr")  # only with BASIL PVC

SCRIPT = "brc_IDP_ASL"

# Global tissue ROIs: (name in region_analysis csv, short name, description)
GLOBAL_ROIS = [
    ("80%+GM",            "GM",          "grey matter (GM PVE > 0.8)"),
    ("gmmask_pure_cort",  "cortical_GM", "cortical grey matter (GM PVE > 0.8, excluding subcortical structures and cerebellum)"),
    ("90%+WM",            "WM",          "white matter (WM PVE > 0.9)"),
    ("wmmask_pure_cereb", "cerebral_WM", "cerebral white matter (WM PVE > 0.9, excluding cerebellum)"),
]

# Harvard-Oxford ROIs (names as in the FSL atlas / oxford_asl region analysis output). Cortical ROIs are bilateral.
HO_CORTICAL = [
    "Frontal Pole", "Insular Cortex", "Superior Frontal Gyrus", "Middle Frontal Gyrus",
    "Inferior Frontal Gyrus, pars triangularis", "Inferior Frontal Gyrus, pars opercularis", "Precentral Gyrus",
    "Temporal Pole", "Superior Temporal Gyrus, anterior division", "Superior Temporal Gyrus, posterior division",
    "Middle Temporal Gyrus, anterior division", "Middle Temporal Gyrus, posterior division",
    "Middle Temporal Gyrus, temporooccipital part", "Inferior Temporal Gyrus, anterior division",
    "Inferior Temporal Gyrus, posterior division", "Inferior Temporal Gyrus, temporooccipital part",
    "Postcentral Gyrus", "Superior Parietal Lobule", "Supramarginal Gyrus, anterior division",
    "Supramarginal Gyrus, posterior division", "Angular Gyrus", "Lateral Occipital Cortex, superior division",
    "Lateral Occipital Cortex, inferior division", "Intracalcarine Cortex", "Frontal Medial Cortex",
    "Juxtapositional Lobule Cortex (formerly Supplementary Motor Cortex)", "Subcallosal Cortex",
    "Paracingulate Gyrus", "Cingulate Gyrus, anterior division", "Cingulate Gyrus, posterior division",
    "Precuneous Cortex", "Cuneal Cortex", "Frontal Orbital Cortex", "Parahippocampal Gyrus, anterior division",
    "Parahippocampal Gyrus, posterior division", "Lingual Gyrus", "Temporal Fusiform Cortex, anterior division",
    "Temporal Fusiform Cortex, posterior division", "Temporal Occipital Fusiform Cortex", "Occipital Fusiform Gyrus",
    "Frontal Operculum Cortex", "Central Opercular Cortex", "Parietal Operculum Cortex", "Planum Polare",
    "Heschl's Gyrus (includes H1 and H2)", "Planum Temporale", "Supracalcarine Cortex", "Occipital Pole",
]
# Lateral ventricles are left out (no perfusion)
HO_SUBCORTICAL = [
    "Left Cerebral White Matter", "Left Cerebral Cortex", "Left Thalamus", "Left Caudate", "Left Putamen",
    "Left Pallidum", "Brain-Stem", "Left Hippocampus", "Left Amygdala", "Left Accumbens",
    "Right Cerebral White Matter", "Right Cerebral Cortex", "Right Thalamus", "Right Caudate", "Right Putamen",
    "Right Pallidum", "Right Hippocampus", "Right Amygdala", "Right Accumbens",
]

CBF_UNITS = "ml/100g/min"
ATT_UNITS = "s"


def short_name(roi):
    """Harvard-Oxford ROI name -> short IDP name component"""
    name = re.sub(r"\(.*?\)", "", roi)
    name = re.sub(r"^Left ", "L_", name)
    name = re.sub(r"^Right ", "R_", name)
    for long, short in [("anterior division", "ant"), ("posterior division", "post"), ("superior division", "sup"),
                        ("inferior division", "inf"), ("temporooccipital part", "to"), ("'", "")]:
        name = name.replace(long, short)
    name = re.sub(r"[^A-Za-z0-9]+", "_", name).strip("_")
    return name[:2] + name[2:].lower() if name[:2] in ("L_", "R_") else name.lower()


def build_idps():
    """List of IDPs: (short name, csv suffix, roi name, requirement, units, description)

    csv suffix: region_analysis<suffix>.csv
    requirement: None, 'multidelay' (arrival time only estimated for multi-PLD/TI data) or 'pvc' (BASIL PVC)
    """
    idps = []
    for roi, short, desc in GLOBAL_ROIS:
        idps.append(("ASL_CBF_" + short, "", roi, None, CBF_UNITS,
                     "Mean CBF in %s (from ASL data)" % desc))
    for roi, short, desc in GLOBAL_ROIS:
        idps.append(("ASL_ATT_" + short, "_arrival", roi, "multidelay", ATT_UNITS,
                     "Mean arterial transit time in %s (from multi-delay ASL data)" % desc))
    # BASIL partial volume corrected GM/WM CBF in all voxels containing >10% of the tissue
    idps.append(("ASL_CBF_PVC_GM", "_gm", "10%+GM", "pvc", CBF_UNITS,
                 "Mean partial volume corrected GM CBF in voxels with GM PVE > 0.1 (from ASL data, BASIL PVC)"))
    idps.append(("ASL_CBF_PVC_WM", "_wm", "10%+WM", "pvc", CBF_UNITS,
                 "Mean partial volume corrected WM CBF in voxels with WM PVE > 0.1 (from ASL data, BASIL PVC)"))
    for rois, atlas in [(HO_CORTICAL, "Harvard-Oxford cortical atlas, bilateral"),
                        (HO_SUBCORTICAL, "Harvard-Oxford subcortical atlas")]:
        for roi in rois:
            idps.append(("ASL_CBF_HO_" + short_name(roi), "", roi, None, CBF_UNITS,
                         "Mean CBF in %s (%s) (from ASL data)" % (roi, atlas)))
    for rois, atlas in [(HO_CORTICAL, "Harvard-Oxford cortical atlas, bilateral"),
                        (HO_SUBCORTICAL, "Harvard-Oxford subcortical atlas")]:
        for roi in rois:
            idps.append(("ASL_ATT_HO_" + short_name(roi), "_arrival", roi, "multidelay", ATT_UNITS,
                         "Mean arterial transit time in %s (%s) (from multi-delay ASL data)" % (roi, atlas)))
    return idps


IDPS = build_idps()


def image_exists(path):
    return any(os.path.exists(path + ext) for ext in (".nii.gz", ".nii"))


def read_table(path):
    """region analysis csv -> {roi name: mean}"""
    table = {}
    if os.path.isfile(path):
        with open(path, newline="") as f:
            for row in csv.DictReader(f):
                table[row["name"]] = row.get("Mean", "")
    return table


def fmt(value):
    try:
        v = float(value)
    except (TypeError, ValueError):
        return "NaN"   # empty field: fewer than 10 voxels in the ROI
    return "NaN" if not math.isfinite(v) else "%g" % v


def get_values(subject_dir):
    available = {
        None: True,
        "multidelay": image_exists(os.path.join(subject_dir, ARRIVAL_IMAGE)),
        "pvc": os.path.isdir(os.path.join(subject_dir, PVC_FOLDER)),
    }
    tables = {}
    values = []
    for _, suffix, roi, requirement, _, _ in IDPS:
        if not available[requirement]:
            values.append("NaN")
            continue
        if suffix not in tables:
            tables[suffix] = read_table(os.path.join(subject_dir, REGION_FOLDER, "region_analysis%s.csv" % suffix))
        values.append(fmt(tables[suffix].get(roi)))
    return values


def main():
    if len(sys.argv) != 2:
        sys.stderr.write("Usage: %s <subject dir> | --list\n" % os.path.basename(sys.argv[0]))
        sys.exit(1)
    if sys.argv[1] == "--list":
        for idx, (name, _, _, _, units, desc) in enumerate(IDPS, 1):
            print("%-57s %-29s %d\t    \" IDP_%s\\t%s\\tfloat\\t%s \"" % (name, SCRIPT, idx, name, units, desc))
    else:
        print(" ".join(get_values(sys.argv[1])))


if __name__ == "__main__":
    main()

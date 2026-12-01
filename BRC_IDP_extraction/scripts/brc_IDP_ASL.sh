#!/bin/bash
# Last update: 27/11/2026

# ASL (perfusion) IDPs: mean CBF and arterial transit time in tissue and Harvard-Oxford atlas ROIs, from the
# oxford_asl region analysis run by the BRC perfusion pipeline. The IDPs are defined in brc_IDP_ASL.py.
#
# Copyright 2026 University of Nottingham
#

set -e

AnalysisFolderName="analysis"

scriptName=`basename "$0"`
direc=$1
IDP_folder_name=$2

result=`${BRC_IDPEXTRACT_SCR}/brc_IDP_ASL.py ${direc}`

echo $result > ${direc}/${AnalysisFolderName}/${IDP_folder_name}/${scriptName%.*}.txt
echo $result
